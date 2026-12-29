import CoreData

/// Dostarcza listy zakupów.

// MARK: - Protokół

nonisolated protocol ListsDataService: Sendable {
	/// Zwraca listy główne w kolejności wyświetlania (według `sortOrder`).
	func mainLists() async throws -> [ShoppingList]

	/// Zwraca listę główną o podanym identyfikatorze – z jej pozycjami i sublistami.
	func list(id: UUID) async throws -> ShoppingList

	/// Tworzy nową listę główną o podanej nazwie i dopisuje ją na koniec list głównych
	/// (`sortOrder` większy od pozostałych).
	func createList(name: String) async throws -> ShoppingList

	/// Przenosi listy główne przed listę `beforeListID` lub – gdy jest `nil` – na koniec, zmieniając ich
	/// `sortOrder`. Przenoszone listy zachowują swoją wzajemną kolejność. Zwraca zmienione listy
	/// (z nowym `sortOrder`).
	func moveLists(ids: [UUID], beforeListID: UUID?) async throws -> [ShoppingList]

	/// Zmienia nazwę listy głównej.
	func renameList(id: UUID, name: String) async throws

	/// Usuwa listę główną razem z jej sublistami i pozycjami.
	func deleteList(id: UUID) async throws

	/// Tworzy nową sublistę o podanej nazwie i dopisuje ją na koniec sublist wskazanej listy głównej
	/// (`sortOrder` większy od pozostałych).
	func createSublist(name: String, listID: UUID) async throws -> ShoppingList

	/// Przenosi sublisty wskazanej listy głównej przed sublistę `beforeSublistID` lub – gdy jest `nil` –
	/// na koniec, zmieniając ich `sortOrder`. Przenoszone sublisty zachowują swoją wzajemną kolejność.
	/// Zwraca zmienione sublisty (z nowym `sortOrder`).
	func moveSublists(ids: [UUID], beforeSublistID: UUID?, listID: UUID) async throws -> [ShoppingList]

	/// Zmienia nazwę sublisty wskazanej listy głównej.
	func renameSublist(id: UUID, name: String, listID: UUID) async throws

	/// Usuwa sublistę wskazanej listy głównej razem z jej pozycjami.
	func deleteSublist(id: UUID, listID: UUID) async throws

	/// Tworzy nową pozycję o podanej nazwie i dopisuje ją na koniec pozycji listy głównej
	/// albo – gdy podano `sublistID` – na koniec pozycji jej sublisty (`sortOrder` większy od pozostałych).
	func createItem(name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem

	/// Zmienia nazwę pozycji listy głównej albo – gdy podano `sublistID` – pozycji jej sublisty.
	/// Zwraca zmienioną pozycję (z nową nazwą i datą zmiany).
	func renameItem(id: UUID, name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem

	/// Odhacza pozycję listy głównej albo – gdy podano `sublistID` – pozycję jej sublisty, lub cofa
	/// odhaczenie. Zwraca zmienioną pozycję (ze stanem i datą odhaczenia oraz datą zmiany).
	func setItemChecked(_ isChecked: Bool, id: UUID, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem

	/// Usuwa pozycję listy głównej albo – gdy podano `sublistID` – pozycję jej sublisty.
	func deleteItem(id: UUID, listID: UUID, sublistID: UUID?) async throws

	/// Przenosi pozycje listy głównej albo – gdy podano `sublistID` – pozycje jej sublisty przed pozycję
	/// `beforeItemID` lub – gdy jest `nil` – na koniec, zmieniając ich `sortOrder`. Przenoszone pozycje
	/// zachowują swoją wzajemną kolejność. Zwraca zmienione pozycje (z nowym `sortOrder` i datą zmiany).
	func moveItems(ids: [UUID], beforeItemID: UUID?, listID: UUID, sublistID: UUID?) async throws -> [ShoppingItem]

	/// Strumień zdarzeń „dane zmieniły się poza aplikacją” (np. pobrane z iCloud); po zdarzeniu ekrany
	/// pobierają dane ponownie. Zmiany zapisane przez aplikację nie są zgłaszane.
	func remoteChanges() -> AsyncStream<Void>
}

// MARK: - Implementacja

/// Przechowuje listy w magazynie Core Data. Każda operacja działa w nowym kontekście w tle; encje nie wychodzą
/// poza `perform`, na zewnątrz trafiają tylko struktury `ShoppingList` i `ShoppingItem`.
nonisolated final class ListsDataServiceImp: ListsDataService {

	private let persistence: PersistenceController

	init(persistence: PersistenceController) {
		self.persistence = persistence
	}

	// MARK: - Zmiany spoza aplikacji

	func remoteChanges() -> AsyncStream<Void> {
		persistence.remoteChanges()
	}

	// MARK: - Listy

	func mainLists() async throws -> [ShoppingList] {
		try await perform { context in
			try Self.fetchMainLists(in: context).compactMap { $0.toModel() }.sortedForDisplay()
		}
	}

	func list(id: UUID) async throws -> ShoppingList {
		try await perform { context in
			guard let list = try Self.fetchList(id: id, in: context).toModel() else {
				throw ListsDataServiceError.listNotFound(id: id)
			}

			return list
		}
	}

	func createList(name: String) async throws -> ShoppingList {
		try await perform { context in
			let sortOrder = try Self.fetchMainLists(in: context).compactMap { $0.toModel() }.nextSortOrder
			let list = ShoppingList(name: name, createdAt: Date(), sortOrder: sortOrder)
			Self.insert(list, parent: nil, into: context)
			return list
		}
	}

	func moveLists(ids: [UUID], beforeListID: UUID?) async throws -> [ShoppingList] {
		try await perform { context in
			let entities = try Self.fetchMainLists(in: context)
			let lists = entities.compactMap { $0.toModel() }

			if let missingID = (ids + [beforeListID].compactMap { $0 }).first(where: { id in
				!lists.contains { $0.id == id }
			}) {
				throw ListsDataServiceError.listNotFound(id: missingID)
			}

			let sortOrders = lists.sortOrdersAfterMoving(ids, before: beforeListID)
			var movedLists: [ShoppingList] = []
			for entity in entities {
				guard let id = entity.id, let sortOrder = sortOrders[id] else { continue }

				entity.sortOrder = sortOrder
				if let list = entity.toModel() {
					movedLists.append(list)
				}
			}
			return movedLists.sortedForDisplay()
		}
	}

	func renameList(id: UUID, name: String) async throws {
		try await perform { context in
			try Self.fetchList(id: id, in: context).name = name
		}
	}

	func deleteList(id: UUID) async throws {
		try await perform { context in
			// Sublisty i pozycje usuwa Core Data (reguła Cascade).
			context.delete(try Self.fetchList(id: id, in: context))
		}
	}

	// MARK: - Sublisty

	func createSublist(name: String, listID: UUID) async throws -> ShoppingList {
		try await perform { context in
			let parent = try Self.fetchList(id: listID, in: context)
			let sortOrder = Self.sublists(of: parent).compactMap { $0.toModel() }.nextSortOrder
			let sublist = ShoppingList(name: name, createdAt: Date(), sortOrder: sortOrder)
			Self.insert(sublist, parent: parent, into: context)
			return sublist
		}
	}

	func moveSublists(ids: [UUID], beforeSublistID: UUID?, listID: UUID) async throws -> [ShoppingList] {
		try await perform { context in
			let entities = Self.sublists(of: try Self.fetchList(id: listID, in: context))
			let sublists = entities.compactMap { $0.toModel() }

			if let missingID = (ids + [beforeSublistID].compactMap { $0 }).first(where: { id in
				!sublists.contains { $0.id == id }
			}) {
				throw ListsDataServiceError.sublistNotFound(id: missingID)
			}

			let sortOrders = sublists.sortOrdersAfterMoving(ids, before: beforeSublistID)
			var movedSublists: [ShoppingList] = []
			for entity in entities {
				guard let id = entity.id, let sortOrder = sortOrders[id] else { continue }

				entity.sortOrder = sortOrder
				if let sublist = entity.toModel() {
					movedSublists.append(sublist)
				}
			}
			return movedSublists.sortedForDisplay()
		}
	}

	func renameSublist(id: UUID, name: String, listID: UUID) async throws {
		try await perform { context in
			try Self.fetchSublist(id: id, listID: listID, in: context).name = name
		}
	}

	func deleteSublist(id: UUID, listID: UUID) async throws {
		try await perform { context in
			// Pozycje sublisty usuwa Core Data (reguła Cascade).
			context.delete(try Self.fetchSublist(id: id, listID: listID, in: context))
		}
	}

	// MARK: - Pozycje

	func createItem(name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
		try await perform { context in
			let owner = try Self.fetchItemOwner(listID: listID, sublistID: sublistID, in: context)
			let now = Date()
			let item = ShoppingItem(
				name: name,
				sortOrder: Self.items(of: owner).compactMap { $0.toModel() }.nextSortOrder,
				createdAt: now,
				updatedAt: now
			)
			Self.insert(item, into: owner, context: context)
			return item
		}
	}

	func renameItem(id: UUID, name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
		try await updateItem(id: id, listID: listID, sublistID: sublistID) {
			$0.name = name
		}
	}

	func setItemChecked(_ isChecked: Bool, id: UUID, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
		try await updateItem(id: id, listID: listID, sublistID: sublistID) {
			$0.isChecked = isChecked
			$0.checkedAt = isChecked ? Date() : nil
			$0.checkedBy = nil	// Konto iCloud jeszcze niedostępne – autor odhaczenia nieznany.
		}
	}

	func deleteItem(id: UUID, listID: UUID, sublistID: UUID?) async throws {
		try await perform { context in
			let owner = try Self.fetchItemOwner(listID: listID, sublistID: sublistID, in: context)
			context.delete(try Self.fetchItem(id: id, in: owner, context: context))
		}
	}

	func moveItems(ids: [UUID], beforeItemID: UUID?, listID: UUID, sublistID: UUID?) async throws -> [ShoppingItem] {
		try await perform { context in
			let owner = try Self.fetchItemOwner(listID: listID, sublistID: sublistID, in: context)
			let entities = Self.items(of: owner)
			let items = entities.compactMap { $0.toModel() }

			if let missingID = (ids + [beforeItemID].compactMap { $0 }).first(where: { id in
				!items.contains { $0.id == id }
			}) {
				throw ListsDataServiceError.itemNotFound(id: missingID)
			}

			let sortOrders = items.sortOrdersAfterMoving(ids, before: beforeItemID)
			let now = Date()
			var movedItems: [ShoppingItem] = []
			for entity in entities {
				guard let id = entity.id, let sortOrder = sortOrders[id] else { continue }

				entity.sortOrder = sortOrder
				entity.updatedAt = now
				if let item = entity.toModel() {
					movedItems.append(item)
				}
			}
			return movedItems.sortedForDisplay()
		}
	}

	/// Zmienia pozycję listy głównej albo jej sublisty i ustawia jej datę zmiany; zwraca zmienioną pozycję.
	private func updateItem(
		id: UUID,
		listID: UUID,
		sublistID: UUID?,
		_ change: @escaping @Sendable (ShoppingItemEntity) -> Void
	) async throws -> ShoppingItem {
		try await perform { context in
			let owner = try Self.fetchItemOwner(listID: listID, sublistID: sublistID, in: context)
			let entity = try Self.fetchItem(id: id, in: owner, context: context)
			change(entity)
			entity.updatedAt = Date()

			guard let item = entity.toModel() else {
				throw ListsDataServiceError.itemNotFound(id: id)
			}

			return item
		}
	}

	// MARK: - Kontekst

	/// Wykonuje operację w nowym kontekście w tle i zapisuje zmiany, jeśli są.
	/// Błąd zapisu zamienia na `ListsDataServiceError.saveFailed`.
	private func perform<T: Sendable>(
		_ operation: @escaping @Sendable (NSManagedObjectContext) throws -> T
	) async throws -> T {
		let context = persistence.newBackgroundContext()
		return try await context.perform {
			let result = try operation(context)

			guard context.hasChanges else { return result }

			do {
				try context.save()
			} catch {
				AppLogger.error("Persistence: saving changes failed: \(error)")
				context.rollback()
				throw ListsDataServiceError.saveFailed(error)
			}

			return result
		}
	}

	// MARK: - Wstawianie

	/// Wstawia encję listy (bez pozycji i sublist) podpiętą do listy `parent`; `nil` – lista główna.
	private static func insert(
		_ list: ShoppingList,
		parent: ShoppingListEntity?,
		into context: NSManagedObjectContext
	) {
		let entity = ShoppingListEntity(context: context)
		entity.id = list.id
		entity.name = list.name
		entity.createdAt = list.createdAt
		entity.sortOrder = list.sortOrder
		entity.parent = parent
	}

	/// Wstawia encję pozycji podpiętą do listy albo sublisty `owner`.
	private static func insert(_ item: ShoppingItem, into owner: ShoppingListEntity, context: NSManagedObjectContext) {
		let entity = ShoppingItemEntity(context: context)
		entity.id = item.id
		entity.name = item.name
		entity.sortOrder = item.sortOrder
		entity.createdAt = item.createdAt
		entity.updatedAt = item.updatedAt
		entity.createdBy = item.createdBy
		entity.isChecked = item.isChecked
		entity.checkedAt = item.checkedAt
		entity.checkedBy = item.checkedBy
		entity.list = owner
	}

	// MARK: - Wyszukiwanie

	/// Wszystkie listy główne (bez określonej kolejności) z pozycjami i sublistami.
	private static func fetchMainLists(in context: NSManagedObjectContext) throws -> [ShoppingListEntity] {
		let request = ShoppingListEntity.fetchRequest()
		request.predicate = NSPredicate(format: "parent == nil")
		request.relationshipKeyPathsForPrefetching = ["items", "sublists", "sublists.items"]
		return try context.fetch(request)
	}

	/// Lista główna o podanym identyfikatorze; rzuca błąd, gdy jej nie ma.
	private static func fetchList(id: UUID, in context: NSManagedObjectContext) throws -> ShoppingListEntity {
		let request = ShoppingListEntity.fetchRequest()
		request.predicate = NSPredicate(format: "id == %@ AND parent == nil", id as CVarArg)
		request.relationshipKeyPathsForPrefetching = ["items", "sublists", "sublists.items"]
		request.fetchLimit = 1

		guard let list = try context.fetch(request).first else {
			throw ListsDataServiceError.listNotFound(id: id)
		}

		return list
	}

	/// Sublista wskazanej listy głównej; rzuca błąd, gdy nie ma listy albo sublisty (w tej kolejności).
	private static func fetchSublist(
		id: UUID,
		listID: UUID,
		in context: NSManagedObjectContext
	) throws -> ShoppingListEntity {
		let list = try fetchList(id: listID, in: context)
		let request = ShoppingListEntity.fetchRequest()
		request.predicate = NSPredicate(format: "id == %@ AND parent == %@", id as CVarArg, list)
		request.fetchLimit = 1

		guard let sublist = try context.fetch(request).first else {
			throw ListsDataServiceError.sublistNotFound(id: id)
		}

		return sublist
	}

	/// Lista główna albo – gdy podano `sublistID` – jej sublista, do której należą pozycje.
	private static func fetchItemOwner(
		listID: UUID,
		sublistID: UUID?,
		in context: NSManagedObjectContext
	) throws -> ShoppingListEntity {
		guard let sublistID else { return try fetchList(id: listID, in: context) }

		return try fetchSublist(id: sublistID, listID: listID, in: context)
	}

	/// Pozycja listy albo sublisty `owner`; rzuca błąd, gdy jej nie ma.
	private static func fetchItem(
		id: UUID,
		in owner: ShoppingListEntity,
		context: NSManagedObjectContext
	) throws -> ShoppingItemEntity {
		let request = ShoppingItemEntity.fetchRequest()
		request.predicate = NSPredicate(format: "id == %@ AND list == %@", id as CVarArg, owner)
		request.fetchLimit = 1

		guard let item = try context.fetch(request).first else {
			throw ListsDataServiceError.itemNotFound(id: id)
		}

		return item
	}

	/// Encje sublist listy głównej.
	private static func sublists(of list: ShoppingListEntity) -> Set<ShoppingListEntity> {
		list.sublists as? Set<ShoppingListEntity> ?? []
	}

	/// Encje pozycji listy albo sublisty.
	private static func items(of owner: ShoppingListEntity) -> Set<ShoppingItemEntity> {
		owner.items as? Set<ShoppingItemEntity> ?? []
	}

}
