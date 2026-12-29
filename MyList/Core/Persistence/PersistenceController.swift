import CoreData
import Synchronization

/// Stos Core Data aplikacji: kontener z magazynem list, sublist i pozycji (na dysku albo w pamięci),
/// opcjonalnie synchronizowany z prywatną bazą CloudKit.

nonisolated final class PersistenceController: Sendable {

	/// Autor zmian zapisywany w historii zmian; pozwoli odróżnić zmiany aplikacji od zmian z iCloud.
	private static let transactionAuthor = "app"

	/// Argument uruchomienia (tylko DEBUG), który po załadowaniu magazynu tworzy schemat w CloudKit Development.
	private static let initializeCloudKitSchemaArgument = "-initializeCloudKitSchema"

	private let container: NSPersistentCloudKitContainer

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

	// MARK: - Wstawianie list

	/// Wstawia listy z sublistami i pozycjami (z ich identyfikatorami i datami) i zapisuje je;
	/// do testów i podglądów. Rzuca `PersistenceError.saveFailed`, gdy zapis się nie uda.
	func insert(_ lists: [ShoppingList]) throws {
		let context = newBackgroundContext()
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
