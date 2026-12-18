import Foundation

/// Dostarcza listy zakupów.

// MARK: - Protokół

nonisolated protocol ListsDataService: Sendable {
	func mainLists() async throws -> [ShoppingList]

	/// Zwraca listę główną o podanym identyfikatorze – z jej pozycjami i sublistami.
	func list(id: UUID) async throws -> ShoppingList

	/// Tworzy nową listę główną o podanej nazwie i dopisuje ją na koniec list głównych.
	func createList(name: String) async throws -> ShoppingList

	/// Zmienia nazwę listy głównej.
	func renameList(id: UUID, name: String) async throws

	/// Usuwa listę główną razem z jej sublistami i pozycjami.
	func deleteList(id: UUID) async throws

	/// Tworzy nową sublistę o podanej nazwie i dopisuje ją na koniec sublist wskazanej listy głównej.
	func createSublist(name: String, listID: UUID) async throws -> ShoppingList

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
}

// MARK: - Implementacja

/// Przechowuje listy w pamięci; aktor chroni je przed równoczesną zmianą.
actor ListsDataServiceImp: ListsDataService {

	private var lists: [ShoppingList]

	init(lists: [ShoppingList] = ShoppingList.samples) {
		self.lists = lists
	}

	func mainLists() async throws -> [ShoppingList] {
		lists
	}

	func list(id: UUID) async throws -> ShoppingList {
		guard let list = lists.first(where: { $0.id == id }) else {
			throw ListsDataServiceError.listNotFound(id: id)
		}

		return list
	}

	func createList(name: String) async throws -> ShoppingList {
		let list = ShoppingList(name: name, createdAt: Date())
		lists.append(list)
		return list
	}

	func renameList(id: UUID, name: String) async throws {
		guard let index = lists.firstIndex(where: { $0.id == id }) else {
			throw ListsDataServiceError.listNotFound(id: id)
		}

		lists[index].name = name
	}

	func deleteList(id: UUID) async throws {
		guard let index = lists.firstIndex(where: { $0.id == id }) else {
			throw ListsDataServiceError.listNotFound(id: id)
		}

		lists.remove(at: index)
	}

	func createSublist(name: String, listID: UUID) async throws -> ShoppingList {
		guard let index = lists.firstIndex(where: { $0.id == listID }) else {
			throw ListsDataServiceError.listNotFound(id: listID)
		}

		let sublist = ShoppingList(name: name, createdAt: Date())
		lists[index].sublists.append(sublist)
		return sublist
	}

	func renameSublist(id: UUID, name: String, listID: UUID) async throws {
		let (listIndex, sublistIndex) = try indices(ofSublist: id, inList: listID)
		lists[listIndex].sublists[sublistIndex].name = name
	}

	func deleteSublist(id: UUID, listID: UUID) async throws {
		let (listIndex, sublistIndex) = try indices(ofSublist: id, inList: listID)
		lists[listIndex].sublists.remove(at: sublistIndex)
	}

	func createItem(name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
		if let sublistID {
			let (listIndex, sublistIndex) = try indices(ofSublist: sublistID, inList: listID)
			return append(itemNamed: name, to: &lists[listIndex].sublists[sublistIndex].items)
		}

		guard let listIndex = lists.firstIndex(where: { $0.id == listID }) else {
			throw ListsDataServiceError.listNotFound(id: listID)
		}

		return append(itemNamed: name, to: &lists[listIndex].items)
	}

	/// Dopisuje nową pozycję na koniec podanej tablicy – z `sortOrder` większym od pozostałych pozycji.
	private func append(itemNamed name: String, to items: inout [ShoppingItem]) -> ShoppingItem {
		let now = Date()
		let item = ShoppingItem(name: name, sortOrder: items.nextSortOrder, createdAt: now, updatedAt: now)
		items.append(item)
		return item
	}

	func renameItem(id: UUID, name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
		if let sublistID {
			let (listIndex, sublistIndex) = try indices(ofSublist: sublistID, inList: listID)
			return try rename(item: id, in: &lists[listIndex].sublists[sublistIndex].items, to: name)
		}

		guard let listIndex = lists.firstIndex(where: { $0.id == listID }) else {
			throw ListsDataServiceError.listNotFound(id: listID)
		}

		return try rename(item: id, in: &lists[listIndex].items, to: name)
	}

	func setItemChecked(_ isChecked: Bool, id: UUID, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
		if let sublistID {
			let (listIndex, sublistIndex) = try indices(ofSublist: sublistID, inList: listID)
			return try setChecked(isChecked, item: id, in: &lists[listIndex].sublists[sublistIndex].items)
		}

		guard let listIndex = lists.firstIndex(where: { $0.id == listID }) else {
			throw ListsDataServiceError.listNotFound(id: listID)
		}

		return try setChecked(isChecked, item: id, in: &lists[listIndex].items)
	}

	/// Zmienia nazwę i datę zmiany pozycji w podanej tablicy; rzuca błąd, gdy pozycji nie ma.
	private func rename(item id: UUID, in items: inout [ShoppingItem], to name: String) throws -> ShoppingItem {
		try update(item: id, in: &items) {
			$0.name = name
		}
	}

	func deleteItem(id: UUID, listID: UUID, sublistID: UUID?) async throws {
		if let sublistID {
			let (listIndex, sublistIndex) = try indices(ofSublist: sublistID, inList: listID)
			try remove(item: id, from: &lists[listIndex].sublists[sublistIndex].items)
			return
		}

		guard let listIndex = lists.firstIndex(where: { $0.id == listID }) else {
			throw ListsDataServiceError.listNotFound(id: listID)
		}

		try remove(item: id, from: &lists[listIndex].items)
	}

	func moveItems(ids: [UUID], beforeItemID: UUID?, listID: UUID, sublistID: UUID?) async throws -> [ShoppingItem] {
		if let sublistID {
			let (listIndex, sublistIndex) = try indices(ofSublist: sublistID, inList: listID)
			return try move(items: ids, before: beforeItemID, in: &lists[listIndex].sublists[sublistIndex].items)
		}

		guard let listIndex = lists.firstIndex(where: { $0.id == listID }) else {
			throw ListsDataServiceError.listNotFound(id: listID)
		}

		return try move(items: ids, before: beforeItemID, in: &lists[listIndex].items)
	}

	/// Ustawia pozycjom w podanej tablicy `sortOrder` odpowiadający przeniesieniu przed wskazaną pozycję albo
	/// na koniec; rzuca błąd, gdy którejś z pozycji nie ma. Przy błędzie tablica się nie zmienia.
	private func move(
		items ids: [UUID],
		before beforeItemID: UUID?,
		in items: inout [ShoppingItem]
	) throws -> [ShoppingItem] {
		if let missingID = (ids + [beforeItemID].compactMap { $0 }).first(where: { id in
			!items.contains { $0.id == id }
		}) {
			throw ListsDataServiceError.itemNotFound(id: missingID)
		}

		let sortOrders = items.sortOrdersAfterMoving(ids, before: beforeItemID)
		let now = Date()
		var movedItems: [ShoppingItem] = []
		for index in items.indices {
			guard let sortOrder = sortOrders[items[index].id] else { continue }

			items[index].sortOrder = sortOrder
			items[index].updatedAt = now
			movedItems.append(items[index])
		}
		return movedItems
	}

	/// Usuwa pozycję z podanej tablicy; rzuca błąd, gdy pozycji nie ma.
	private func remove(item id: UUID, from items: inout [ShoppingItem]) throws {
		guard let index = items.firstIndex(where: { $0.id == id }) else {
			throw ListsDataServiceError.itemNotFound(id: id)
		}

		items.remove(at: index)
	}

	/// Odhacza pozycję w podanej tablicy (z datą odhaczenia) albo cofa odhaczenie; rzuca błąd, gdy pozycji nie ma.
	private func setChecked(_ isChecked: Bool, item id: UUID, in items: inout [ShoppingItem]) throws -> ShoppingItem {
		try update(item: id, in: &items) {
			$0.isChecked = isChecked
			$0.checkedAt = isChecked ? Date() : nil
			$0.checkedBy = nil	// Konto iCloud jeszcze niedostępne – autor odhaczenia nieznany.
		}
	}

	/// Zmienia pozycję w podanej tablicy i ustawia jej datę zmiany; rzuca błąd, gdy pozycji nie ma.
	private func update(
		item id: UUID,
		in items: inout [ShoppingItem],
		_ change: (inout ShoppingItem) -> Void
	) throws -> ShoppingItem {
		guard let index = items.firstIndex(where: { $0.id == id }) else {
			throw ListsDataServiceError.itemNotFound(id: id)
		}

		change(&items[index])
		items[index].updatedAt = Date()
		return items[index]
	}

	// MARK: - Wyszukiwanie

	/// Indeks listy głównej i jej sublisty; rzuca błąd, gdy którejś nie ma.
	private func indices(ofSublist sublistID: UUID, inList listID: UUID) throws -> (list: Int, sublist: Int) {
		guard let listIndex = lists.firstIndex(where: { $0.id == listID }) else {
			throw ListsDataServiceError.listNotFound(id: listID)
		}

		guard let sublistIndex = lists[listIndex].sublists.firstIndex(where: { $0.id == sublistID }) else {
			throw ListsDataServiceError.sublistNotFound(id: sublistID)
		}

		return (listIndex, sublistIndex)
	}

}
