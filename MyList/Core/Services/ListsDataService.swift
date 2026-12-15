import Foundation

/// Dostarcza listy zakupów.

// MARK: - Protokół

nonisolated protocol ListsDataService: Sendable {
	func mainLists() async throws -> [ShoppingList]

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
	/// albo – gdy podano `sublistID` – na koniec pozycji jej sublisty.
	func createItem(name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem

	/// Zmienia nazwę pozycji listy głównej albo – gdy podano `sublistID` – pozycji jej sublisty.
	/// Zwraca zmienioną pozycję (z nową nazwą i datą zmiany).
	func renameItem(id: UUID, name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem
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
		let now = Date()
		let item = ShoppingItem(name: name, createdAt: now, updatedAt: now)

		if let sublistID {
			let (listIndex, sublistIndex) = try indices(ofSublist: sublistID, inList: listID)
			lists[listIndex].sublists[sublistIndex].items.append(item)
		} else {
			guard let listIndex = lists.firstIndex(where: { $0.id == listID }) else {
				throw ListsDataServiceError.listNotFound(id: listID)
			}

			lists[listIndex].items.append(item)
		}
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

	/// Zmienia nazwę i datę zmiany pozycji w podanej tablicy; rzuca błąd, gdy pozycji nie ma.
	private func rename(item id: UUID, in items: inout [ShoppingItem], to name: String) throws -> ShoppingItem {
		guard let index = items.firstIndex(where: { $0.id == id }) else {
			throw ListsDataServiceError.itemNotFound(id: id)
		}

		items[index].name = name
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
