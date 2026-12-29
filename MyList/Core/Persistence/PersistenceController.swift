import CloudKit
import CoreData
import Synchronization

/// Stos Core Data aplikacji: kontener z magazynem list, sublist i pozycji (na dysku albo w pamięci),
/// opcjonalnie synchronizowany z prywatną bazą CloudKit.

nonisolated final class PersistenceController: Sendable {

	/// Autor zmian zapisywany w historii zmian; pozwoli odróżnić zmiany aplikacji od zmian z iCloud.
	private static let transactionAuthor = "app"

	/// Autor zapisu po usunięciu duplikatów – inny niż aplikacji, żeby otwarte ekrany pobrały dane ponownie.
	private static let deduplicationAuthor = "app.deduplication"

	/// Argument uruchomienia (tylko DEBUG), który po załadowaniu magazynu tworzy schemat w CloudKit Development.
	private static let initializeCloudKitSchemaArgument = "-initializeCloudKitSchema"

	/// Jak długo trzymać historię zmian. Kontener CloudKit potrzebuje historii od ostatniego wysłania danych
	/// do iCloud; gdy jej zabraknie, synchronizuje wszystko od nowa. Długi zapas chroni przed tym urządzenia,
	/// które długo były offline, a historia i tak nie rośnie bez końca.
	static let historyRetention: TimeInterval = 90 * 24 * 60 * 60

	private let container: NSPersistentCloudKitContainer

	/// Strumień kończący się po pierwszym pobraniu danych z iCloud od załadowania magazynu;
	/// `nil` – magazyn bez synchronizacji (albo jeszcze nie załadowany).
	private let initialImport = Mutex<AsyncStream<Void>?>(nil)

	/// Identyfikator kontenera CloudKit, z którym synchronizowany jest magazyn; `nil` – bez synchronizacji.
	var cloudKitContainerIdentifier: String? {
		container.persistentStoreDescriptions.first?.cloudKitContainerOptions?.containerIdentifier
	}

	/// - Parameter inMemory: `true` – magazyn tylko w pamięci (testy, podglądy), dane znikają po zamknięciu
	///   i nigdy nie są synchronizowane; `false` – plik w domyślnym folderze aplikacji (Application Support).
	convenience init(inMemory: Bool = false) {
		self.init(storeURL: inMemory ? Self.inMemoryURL : nil)
	}

	/// - Parameter storeURL: plik magazynu; `nil` – domyślny plik w folderze aplikacji.
	///   O synchronizacji z iCloud decyduje `loadStores(isCloudSyncEnabled:)`.
	init(storeURL: URL?) {
		container = NSPersistentCloudKitContainer(name: "MyList", managedObjectModel: Self.model)

		guard let description = container.persistentStoreDescriptions.first else {
			AppLogger.error("Persistence: missing store description")
			return
		}

		if let storeURL {
			description.url = storeURL
		}
		description.cloudKitContainerOptions = nil
		description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
		description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
	}

	/// Model wczytany raz dla wszystkich kontenerów – kilka kopii tego samego modelu (np. w testach)
	/// powoduje ostrzeżenia Core Data o wielu encjach dla jednej klasy. `nonisolated(unsafe)`, bo
	/// `NSManagedObjectModel` nie jest `Sendable`, a model po wczytaniu nie jest już zmieniany.
	nonisolated(unsafe) private static let model: NSManagedObjectModel = {
		let bundle = Bundle(for: ShoppingListEntity.self)
		guard
			let url = bundle.url(forResource: "MyList", withExtension: "momd"),
			let model = NSManagedObjectModel(contentsOf: url)
		else {
			AppLogger.error("Persistence: data model 'MyList.momd' not found in \(bundle.bundlePath)")
			return NSManagedObjectModel()
		}

		return model
	}()

	/// Adres magazynu w pamięci – SQLite trzyma wtedy dane tylko w RAM.
	private static let inMemoryURL = URL(filePath: "/dev/null")

	// MARK: - Ładowanie

	/// Synchronicznie ładuje magazyn danych; rzuca `PersistenceError.storeLoadFailed`, gdy się nie uda.
	/// Gdy magazyn jest już załadowany, nic nie robi.
	/// - Parameter isCloudSyncEnabled: `true` – magazyn na dysku synchronizowany z prywatną bazą CloudKit.
	///   Opcje CloudKit trzeba ustawić przed załadowaniem, więc decyzja obowiązuje do końca działania aplikacji.
	func loadStores(isCloudSyncEnabled: Bool = false) throws {
		guard container.persistentStoreCoordinator.persistentStores.isEmpty else { return }

		if let description = container.persistentStoreDescriptions.first {
			description.cloudKitContainerOptions = Self.cloudKitOptions(
				isCloudSyncEnabled: isCloudSyncEnabled,
				storeURL: description.url
			)
		}

		// Pierwszy import zaczyna się zaraz po załadowaniu magazynu, więc zdarzenia trzeba obserwować wcześniej.
		if cloudKitContainerIdentifier != nil {
			observeCloudKitEvents()
		}

		let loadError = Mutex<(any Error)?>(nil)
		container.loadPersistentStores { description, error in
			guard let error else { return }

			AppLogger.error("Persistence: loading store \(description.url?.path() ?? "-") failed: \(error)")
			loadError.withLock { $0 = error }
		}

		if let error = loadError.withLock({ $0 }) {
			throw PersistenceError.storeLoadFailed(error)
		}

		// Kontekst główny scala zmiany z kontekstów w tle i z iCloud; przy konflikcie wygrywają jego zmiany.
		let viewContext = container.viewContext
		viewContext.automaticallyMergesChangesFromParent = true
		viewContext.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
		viewContext.transactionAuthor = Self.transactionAuthor

		purgeHistory(before: Date.now.addingTimeInterval(-Self.historyRetention))

		let syncState = cloudKitContainerIdentifier.map { "sync with \($0)" } ?? "no sync"
		AppLogger.success("Persistence: store loaded (\(syncState))")

		#if DEBUG
			if ProcessInfo.processInfo.arguments.contains(Self.initializeCloudKitSchemaArgument) {
				initializeCloudKitSchema()
			}
		#endif
	}

	/// Opcje CloudKit dla magazynu w `storeURL`; `nil` – bez synchronizacji (wyłączona albo magazyn w pamięci).
	static func cloudKitOptions(isCloudSyncEnabled: Bool, storeURL: URL?) -> NSPersistentCloudKitContainerOptions? {
		guard isCloudSyncEnabled, storeURL != inMemoryURL else { return nil }

		return NSPersistentCloudKitContainerOptions(containerIdentifier: CloudKitConfiguration.containerIdentifier)
	}

	#if DEBUG
		/// Tworzy albo aktualizuje typy rekordów w środowisku Development CloudKit na podstawie modelu danych.
		/// Uruchamiane jednorazowo argumentem `-initializeCloudKitSchema`, np. po zmianie modelu.
		private func initializeCloudKitSchema() {
			guard cloudKitContainerIdentifier != nil else {
				AppLogger.warning("Persistence: CloudKit schema not initialized, sync is disabled")
				return
			}

			do {
				try container.initializeCloudKitSchema()
				AppLogger.success("Persistence: CloudKit schema initialized")
			} catch {
				AppLogger.error("Persistence: initializing CloudKit schema failed: \(error)")
			}
		}
	#endif

	// MARK: - Historia zmian

	/// Usuwa z historii zmian transakcje starsze niż `date`, żeby plik magazynu nie rósł bez końca.
	/// Błąd tylko trafia do loggera – stara historia nie przeszkadza w działaniu aplikacji.
	func purgeHistory(before date: Date) {
		let context = container.newBackgroundContext()
		context.performAndWait {
			do {
				try context.execute(NSPersistentHistoryChangeRequest.deleteHistory(before: date))
				AppLogger.debug("Persistence: change history before \(date) purged")
			} catch {
				AppLogger.error("Persistence: purging change history failed: \(error)")
			}
		}
	}

	// MARK: - Zdarzenia CloudKit

	/// Czeka na zakończenie pierwszego pobrania danych z iCloud, najwyżej `timeout`. Zwraca `true`, gdy
	/// pobranie się zakończyło (także z błędem) albo magazyn nie jest synchronizowany; `false` po upływie limitu.
	func waitForInitialImport(timeout: Duration) async -> Bool {
		guard let stream = initialImport.withLock({ $0 }) else { return true }

		return await Self.waitForFirstElement(of: stream, timeout: timeout)
	}

	/// Czeka na pierwszy element albo koniec strumienia (`true`), najwyżej `timeout` (`false`).
	static func waitForFirstElement(of stream: AsyncStream<Void>, timeout: Duration) async -> Bool {
		await withTaskGroup(of: Bool.self) { group in
			group.addTask {
				for await _ in stream {
					return true
				}
				return !Task.isCancelled
			}
			group.addTask {
				try? await Task.sleep(for: timeout)
				return false
			}

			let result = await group.next() ?? false
			group.cancelAll()
			return result
		}
	}

	/// Obserwuje zdarzenia synchronizacji kontenera do końca działania aplikacji: zapisuje błędy w loggerze
	/// i sygnalizuje koniec pierwszego importu. Rejestruje obserwatora tylko raz.
	private func observeCloudKitEvents() {
		let (stream, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
		let isAlreadyObserving = initialImport.withLock { initialImport in
			guard initialImport == nil else { return true }

			initialImport = stream
			return false
		}

		guard !isAlreadyObserving else { return }

		// Obserwator nie jest usuwany – działa tak długo jak kontener, czyli do końca działania aplikacji.
		_ = NotificationCenter.default.addObserver(
			forName: NSPersistentCloudKitContainer.eventChangedNotification,
			object: container,
			queue: nil
		) { [self] notification in
			guard
				let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
					as? NSPersistentCloudKitContainer.Event,
				event.endDate != nil
			else { return }

			if let error = event.error {
				AppLogger.error("Persistence: CloudKit \(Self.name(of: event.type)) failed: \(error)")
			} else {
				AppLogger.debug("Persistence: CloudKit \(Self.name(of: event.type)) finished")
			}

			guard event.type == .import else { return }

			// Duplikaty usuwane przed sygnałem końca pierwszego importu – ekran startowy pokaże już czyste dane.
			removeDuplicates {
				continuation.yield()
				continuation.finish()
			}
		}
	}

	/// Usuwa duplikaty list i pozycji (patrz `DuplicateRemover`) w kontekście w tle, a potem wywołuje `completion`.
	/// Nie blokuje wątku powiadomienia, bo kontener CloudKit może wtedy jeszcze korzystać z magazynu.
	private func removeDuplicates(completion: @escaping @Sendable () -> Void) {
		let context = newBackgroundContext()
		context.transactionAuthor = Self.deduplicationAuthor
		context.perform { [container] in
			defer { completion() }

			do {
				let removedCount = try DuplicateRemover.removeDuplicates(in: context) { objectID in
					container.recordID(for: objectID)?.recordName
				}

				guard removedCount > 0 else { return }

				try context.save()
				AppLogger.info("Persistence: removed \(removedCount) duplicates")
			} catch {
				AppLogger.error("Persistence: removing duplicates failed: \(error)")
				context.rollback()
			}
		}
	}

	/// Nazwa typu zdarzenia synchronizacji do loggera.
	private static func name(of type: NSPersistentCloudKitContainer.EventType) -> String {
		switch type {
		case .setup:
			"setup"
		case .import:
			"import"
		case .export:
			"export"
		@unknown default:
			"event \(type.rawValue)"
		}
	}

	// MARK: - Zaczynanie od nowa

	/// Odsuwa plik magazynu (np. uszkodzony) jako kopię zapasową i ładuje nowy, pusty magazyn.
	/// Kopia trafia obok oryginału z dopiskiem `-damaged-<czas>`, żeby dało się ją kiedyś odzyskać.
	/// Rzuca `PersistenceError.storeResetFailed`, gdy nie da się przenieść pliku, albo `storeLoadFailed`.
	/// - Parameter isCloudSyncEnabled: jak w `loadStores(isCloudSyncEnabled:)`; przy synchronizacji nowy magazyn
	///   pobiera dane z iCloud.
	func resetStores(isCloudSyncEnabled: Bool = false) throws {
		guard container.persistentStoreCoordinator.persistentStores.isEmpty else {
			AppLogger.warning("Persistence: reset skipped, store is already loaded")
			return
		}

		if let storeURL = container.persistentStoreDescriptions.first?.url, storeURL != Self.inMemoryURL {
			try moveAside(storeURL)
		}

		try loadStores(isCloudSyncEnabled: isCloudSyncEnabled)
		AppLogger.success("Persistence: started over with an empty store")
	}

	/// Przenosi plik SQLite magazynu razem z plikami pomocniczymi (`-wal`, `-shm`) pod nazwę kopii zapasowej.
	private func moveAside(_ storeURL: URL) throws {
		let fileManager = FileManager.default
		let folder = storeURL.deletingLastPathComponent()
		let backupName = "\(storeURL.deletingPathExtension().lastPathComponent)-damaged-"
			+ "\(Int(Date().timeIntervalSince1970)).\(storeURL.pathExtension)"

		for suffix in ["", "-wal", "-shm"] {
			let source = folder.appending(path: storeURL.lastPathComponent + suffix)

			guard fileManager.fileExists(atPath: source.path(percentEncoded: false)) else { continue }

			do {
				try fileManager.moveItem(at: source, to: folder.appending(path: backupName + suffix))
			} catch {
				AppLogger.error("Persistence: moving damaged store file \(source.lastPathComponent) failed: \(error)")
				throw PersistenceError.storeResetFailed(error)
			}
		}
		AppLogger.info("Persistence: damaged store moved aside as '\(backupName)'")
	}

	// MARK: - Konteksty

	/// Nowy kontekst w tle do zapisu zmian; przy konflikcie wygrywają zmiany z tego kontekstu.
	func newBackgroundContext() -> NSManagedObjectContext {
		let context = container.newBackgroundContext()
		context.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
		context.transactionAuthor = Self.transactionAuthor
		return context
	}

	// MARK: - Zmiany spoza aplikacji

	/// Strumień zdarzeń „dane zmieniły się poza aplikacją” (np. pobrane z iCloud) – zgłaszanych tylko
	/// dla zmian innego autora niż aplikacja, więc własne zapisy nie wywołują odświeżania. Każdy strumień
	/// ma własny token historii zmian, liczony od chwili utworzenia strumienia. Obserwacja kończy się
	/// wraz ze strumieniem.
	func remoteChanges() -> AsyncStream<Void> {
		let (stream, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
		let lastToken = Mutex(container.persistentStoreCoordinator.currentPersistentHistoryToken(fromStores: nil))

		// `nonisolated(unsafe)`, bo obserwator (`NSObjectProtocol`) nie jest `Sendable`; po utworzeniu
		// jest już tylko przekazywany do `removeObserver`.
		nonisolated(unsafe) let observer = NotificationCenter.default.addObserver(
			forName: .NSPersistentStoreRemoteChange,
			object: container.persistentStoreCoordinator,
			queue: nil
		) { [self] _ in
			let hasRemoteChanges = lastToken.withLock { token in
				let check = remoteTransactions(after: token)
				token = check.lastToken
				return check.hasRemoteChanges
			}

			guard hasRemoteChanges else { return }

			AppLogger.info("Persistence: data changed outside the app")
			continuation.yield()
		}

		continuation.onTermination = { _ in
			NotificationCenter.default.removeObserver(observer)
		}
		return stream
	}

	/// Sprawdza historię zmian po `token`: czy jest w niej transakcja innego autora niż aplikacja, oraz token
	/// ostatniej transakcji (od niego zaczyna się następne sprawdzenie). Przy błędzie odczytu (np. token
	/// wskazuje usuniętą już historię) zgłasza zmianę, żeby ekrany na wszelki wypadek pobrały dane ponownie,
	/// i zwraca bieżący token, żeby kolejne sprawdzenia nie kończyły się tym samym błędem.
	func remoteTransactions(
		after token: NSPersistentHistoryToken?
	) -> (hasRemoteChanges: Bool, lastToken: NSPersistentHistoryToken?) {
		let context = container.newBackgroundContext()
		return context.performAndWait {
			let request = NSPersistentHistoryChangeRequest.fetchHistory(after: token)
			request.resultType = .transactionsOnly

			do {
				let result = try context.execute(request) as? NSPersistentHistoryResult
				let transactions = result?.result as? [NSPersistentHistoryTransaction] ?? []
				let hasRemoteChanges = transactions.contains { $0.author != Self.transactionAuthor }
				return (hasRemoteChanges, transactions.last?.token ?? token)
			} catch {
				AppLogger.error("Persistence: reading change history failed: \(error)")
				return (true, container.persistentStoreCoordinator.currentPersistentHistoryToken(fromStores: nil))
			}
		}
	}

	// MARK: - Wstawianie list

	/// Wstawia listy z sublistami i pozycjami (z ich identyfikatorami i datami) i zapisuje je;
	/// do testów i podglądów. Rzuca `PersistenceError.saveFailed`, gdy zapis się nie uda.
	/// - Parameter transactionAuthor: autor zapisu w historii zmian; `nil` – aplikacja. Inny autor pozwala
	///   w testach udawać zmiany pobrane z iCloud.
	func insert(_ lists: [ShoppingList], transactionAuthor: String? = nil) throws {
		let context = newBackgroundContext()
		if let transactionAuthor {
			context.transactionAuthor = transactionAuthor
		}
		try context.performAndWait {
			for list in lists {
				let entity = Self.insert(list, parent: nil, into: context)
				for sublist in list.sublists {
					Self.insert(sublist, parent: entity, into: context)
				}
			}

			do {
				try context.save()
			} catch {
				AppLogger.error("Persistence: saving inserted lists failed: \(error)")
				throw PersistenceError.saveFailed(error)
			}
		}
	}

	/// Encja listy z pozycjami (bez sublist) podpięta do listy `parent`; `nil` – lista główna.
	@discardableResult
	private static func insert(
		_ list: ShoppingList,
		parent: ShoppingListEntity?,
		into context: NSManagedObjectContext
	) -> ShoppingListEntity {
		let entity = ShoppingListEntity(context: context)
		entity.id = list.id
		entity.name = list.name
		entity.createdAt = list.createdAt
		entity.sortOrder = list.sortOrder
		entity.parent = parent

		for item in list.items {
			let itemEntity = ShoppingItemEntity(context: context)
			itemEntity.id = item.id
			itemEntity.name = item.name
			itemEntity.sortOrder = item.sortOrder
			itemEntity.createdAt = item.createdAt
			itemEntity.updatedAt = item.updatedAt
			itemEntity.createdBy = item.createdBy
			itemEntity.isChecked = item.isChecked
			itemEntity.checkedAt = item.checkedAt
			itemEntity.checkedBy = item.checkedBy
			itemEntity.list = entity
		}

		return entity
	}

}
