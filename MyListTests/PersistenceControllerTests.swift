import CoreData
import Foundation
import Testing

@testable import MyList

struct PersistenceControllerTests {

	@Test func inMemoryControllerLoadsStore() throws {
		let persistence = PersistenceController(inMemory: true)

		try persistence.loadStores()
	}

	@Test func insertedSamplesAreReadBackAsTheSameLists() throws {
		let persistence = try makePersistence(lists: ShoppingList.samples)

		let lists = try fetch(from: persistence) { context in
			try mainListEntities(in: context).compactMap { $0.toModel() }
		}

		#expect(lists == ShoppingList.samples)
	}

	@Test func sublistHasMainListAsParent() throws {
		let persistence = try makePersistence(lists: ShoppingList.samples)
		let list = ShoppingList.samples[0]

		let (listParentID, sublistParentIDs) = try fetch(from: persistence) { context in
			let listEntity = try #require(try entity(id: list.id, in: context))
			let sublistEntities = try list.sublists.map { try #require(try entity(id: $0.id, in: context)) }
			return (listEntity.parent?.id, sublistEntities.map { $0.parent?.id })
		}

		#expect(listParentID == nil)
		#expect(sublistParentIDs == list.sublists.map { _ in list.id })
	}

	@Test func deletingMainListDeletesItsSublistsAndItems() throws {
		let persistence = try makePersistence(lists: [ShoppingList.samples[0]])

		let (listCount, itemCount) = try fetch(from: persistence) { context in
			let listEntity = try #require(try entity(id: ShoppingList.samples[0].id, in: context))
			context.delete(listEntity)
			try context.save()
			return (
				try context.count(for: ShoppingListEntity.fetchRequest()),
				try context.count(for: ShoppingItemEntity.fetchRequest())
			)
		}

		#expect(listCount == 0)
		#expect(itemCount == 0)
	}

	@Test func deletingSublistDeletesOnlyItsItems() throws {
		let list = ShoppingList.samples[0]
		let deleted = list.sublists[0]
		let persistence = try makePersistence(lists: [list])

		let (remainingList, itemCount) = try fetch(from: persistence) { context in
			let sublistEntity = try #require(try entity(id: deleted.id, in: context))
			context.delete(sublistEntity)
			try context.save()
			return (
				try entity(id: list.id, in: context)?.toModel(),
				try context.count(for: ShoppingItemEntity.fetchRequest())
			)
		}

		var expected = list
		expected.sublists.removeFirst()
		#expect(remainingList == expected)
		#expect(itemCount == list.items.count + expected.sublists.flatMap(\.items).count)
	}

	@Test func entityWithoutIDIsNotConvertedToModel() throws {
		let persistence = try makePersistence(lists: [])

		let (list, item) = try fetch(from: persistence) { context in
			let listEntity = ShoppingListEntity(context: context)
			listEntity.createdAt = Date()
			let itemEntity = ShoppingItemEntity(context: context)
			itemEntity.createdAt = Date()
			itemEntity.updatedAt = Date()
			return (listEntity.toModel(), itemEntity.toModel())
		}

		#expect(list == nil)
		#expect(item == nil)
	}

	@Test func inMemoryControllersDoNotShareData() throws {
		let filled = try makePersistence(lists: ShoppingList.samples)
		let empty = try makePersistence(lists: [])

		let filledCount = try fetch(from: filled) { try $0.count(for: ShoppingListEntity.fetchRequest()) }
		let emptyCount = try fetch(from: empty) { try $0.count(for: ShoppingListEntity.fetchRequest()) }

		#expect(filledCount > 0)
		#expect(emptyCount == 0)
	}

	// MARK: - Magazyn na dysku

	@Test func dataSavedOnDiskIsReadByNewController() throws {
		let folder = try makeTemporaryFolder()
		defer { try? FileManager.default.removeItem(at: folder) }
		let storeURL = folder.appending(path: "MyList.sqlite")
		let writer = PersistenceController(storeURL: storeURL)
		try writer.loadStores()
		try writer.insert(ShoppingList.samples)

		let reader = PersistenceController(storeURL: storeURL)
		try reader.loadStores()

		let lists = try fetch(from: reader) { context in
			try mainListEntities(in: context).compactMap { $0.toModel() }
		}
		#expect(lists == ShoppingList.samples)
	}

	@Test func loadingStoresTwiceKeepsLoadedStore() throws {
		let persistence = try makePersistence(lists: ShoppingList.samples)

		try persistence.loadStores()

		let count = try fetch(from: persistence) { try $0.count(for: ShoppingListEntity.fetchRequest()) }
		#expect(count > 0)
	}

	@Test func damagedStoreFailsToLoadAndResetMovesItAside() throws {
		let folder = try makeTemporaryFolder()
		defer { try? FileManager.default.removeItem(at: folder) }
		let storeURL = folder.appending(path: "MyList.sqlite")
		try Data("not a database".utf8).write(to: storeURL)
		let persistence = PersistenceController(storeURL: storeURL)

		#expect {
			try persistence.loadStores()
		} throws: { error in
			guard case PersistenceError.storeLoadFailed = error else { return false }

			return true
		}

		try persistence.resetStores()
		try persistence.insert([ShoppingList.samples[2]])

		let files = try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
		let count = try fetch(from: persistence) { try $0.count(for: ShoppingListEntity.fetchRequest()) }
		#expect(files.contains { $0.hasPrefix("MyList-damaged-") && $0.hasSuffix(".sqlite") })
		#expect(count == 1)
	}

	// MARK: - Synchronizacja iCloud

	// Magazyn na dysku nie jest tu ładowany z synchronizacją, żeby testy nie wysyłały danych do iCloud.

	@Test func storeOnDiskWithSyncUsesAppCloudKitContainer() {
		let storeURL = FileManager.default.temporaryDirectory.appending(path: "MyList.sqlite")

		let options = PersistenceController.cloudKitOptions(isCloudSyncEnabled: true, storeURL: storeURL)

		#expect(options?.containerIdentifier == CloudKitConfiguration.containerIdentifier)
	}

	@Test func storeOnDiskWithoutSyncHasNoCloudKitOptions() {
		let storeURL = FileManager.default.temporaryDirectory.appending(path: "MyList.sqlite")

		let options = PersistenceController.cloudKitOptions(isCloudSyncEnabled: false, storeURL: storeURL)

		#expect(options == nil)
	}

	@Test func controllerIsNotSyncedBeforeLoading() {
		let persistence = PersistenceController(storeURL: nil)

		#expect(persistence.cloudKitContainerIdentifier == nil)
	}

	@Test func inMemoryStoreLoadedWithSyncIsNotSynced() throws {
		let persistence = PersistenceController(inMemory: true)

		try persistence.loadStores(isCloudSyncEnabled: true)

		#expect(persistence.cloudKitContainerIdentifier == nil)
	}

	// MARK: - Zmiany spoza aplikacji

	/// Autor zapisów pobieranych z iCloud przez `NSPersistentCloudKitContainer`.
	private static let cloudKitImportAuthor = "NSCloudKitMirroringDelegate.import"

	@Test func changesSavedByAppAreNotRemote() throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()

		try persistence.insert(ShoppingList.samples)

		#expect(persistence.remoteTransactions(after: nil).hasRemoteChanges == false)
	}

	@Test func changesSavedByOtherAuthorAreRemoteOnlyOnce() throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		try persistence.insert([ShoppingList.samples[0]])
		let token = persistence.remoteTransactions(after: nil).lastToken

		try persistence.insert([ShoppingList.samples[1]], transactionAuthor: Self.cloudKitImportAuthor)

		let check = persistence.remoteTransactions(after: token)
		#expect(check.hasRemoteChanges)
		#expect(persistence.remoteTransactions(after: check.lastToken).hasRemoteChanges == false)
	}

	@Test(.timeLimit(.minutes(1)))
	func remoteChangesStreamReportsChangeOfOtherAuthor() async throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		var changes = persistence.remoteChanges().makeAsyncIterator()

		try persistence.insert(ShoppingList.samples, transactionAuthor: Self.cloudKitImportAuthor)

		#expect(await changes.next() != nil)
	}

	// MARK: - Historia zmian

	@Test func purgingHistoryRemovesTransactionsBeforeDate() throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		try persistence.insert(ShoppingList.samples, transactionAuthor: Self.cloudKitImportAuthor)

		persistence.purgeHistory(before: Date.now.addingTimeInterval(60))

		#expect(persistence.remoteTransactions(after: nil).hasRemoteChanges == false)
	}

	@Test func purgingHistoryKeepsNewerTransactions() throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		try persistence.insert(ShoppingList.samples, transactionAuthor: Self.cloudKitImportAuthor)

		persistence.purgeHistory(before: Date.now.addingTimeInterval(-PersistenceController.historyRetention))

		#expect(persistence.remoteTransactions(after: nil).hasRemoteChanges)
	}

	@Test func tokenOfPurgedHistoryReportsChangeOnceAndRecovers() throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		try persistence.insert([ShoppingList.samples[0]])
		let purgedToken = persistence.remoteTransactions(after: nil).lastToken
		persistence.purgeHistory(before: Date.now.addingTimeInterval(60))
		try persistence.insert([ShoppingList.samples[1]], transactionAuthor: Self.cloudKitImportAuthor)

		let check = persistence.remoteTransactions(after: purgedToken)

		#expect(check.hasRemoteChanges)
		#expect(persistence.remoteTransactions(after: check.lastToken).hasRemoteChanges == false)
	}

	// MARK: - Pierwsze pobranie z iCloud

	@Test func waitingForInitialImportWithoutSyncEndsAtOnce() async throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()

		#expect(await persistence.waitForInitialImport(timeout: .seconds(60)))
	}

	@Test func waitingEndsWhenStreamReportsEvent() async {
		let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
		continuation.yield()

		#expect(await PersistenceController.waitForFirstElement(of: stream, timeout: .seconds(60)))
	}

	@Test func waitingEndsAfterTimeoutWithoutEvent() async {
		let (stream, continuation) = AsyncStream.makeStream(of: Void.self)

		let isFinished = await PersistenceController.waitForFirstElement(of: stream, timeout: .milliseconds(50))

		#expect(isFinished == false)
		continuation.finish()
	}

	// MARK: - Pomocnicze

	/// Nowy, pusty folder tymczasowy na plik magazynu.
	private func makeTemporaryFolder() throws -> URL {
		let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		return folder
	}

	/// Nowy kontroler w pamięci z załadowanym magazynem i wstawionymi listami.
	private func makePersistence(lists: [ShoppingList]) throws -> PersistenceController {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		try persistence.insert(lists)
		return persistence
	}

	/// Wykonuje odczyt w nowym kontekście w tle kontrolera.
	private func fetch<T>(
		from persistence: PersistenceController,
		_ body: @Sendable (NSManagedObjectContext) throws -> T
	) throws -> T {
		let context = persistence.newBackgroundContext()
		return try context.performAndWait { try body(context) }
	}

	/// Listy główne posortowane według daty utworzenia.
	private func mainListEntities(in context: NSManagedObjectContext) throws -> [ShoppingListEntity] {
		let request = ShoppingListEntity.fetchRequest()
		request.predicate = NSPredicate(format: "parent == nil")
		request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
		return try context.fetch(request)
	}

	/// Lista albo sublista o podanym identyfikatorze.
	private func entity(id: UUID, in context: NSManagedObjectContext) throws -> ShoppingListEntity? {
		let request = ShoppingListEntity.fetchRequest()
		request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
		return try context.fetch(request).first
	}

}
