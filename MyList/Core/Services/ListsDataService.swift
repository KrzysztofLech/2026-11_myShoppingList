import Foundation

/// Dostarcza listy zakupów.

// MARK: - Protokół

nonisolated protocol ListsDataService: Sendable {
	func mainLists() async throws -> [ShoppingList]

	/// Tworzy nową listę główną o podanej nazwie i dopisuje ją na koniec list głównych.
	func createList(name: String) async throws -> ShoppingList

	/// Usuwa listę główną razem z jej pod-listami i pozycjami.
	func deleteList(id: UUID) async throws

	/// Tworzy nową pod-listę o podanej nazwie i dopisuje ją na koniec pod-list wskazanej listy głównej.
	func createSublist(name: String, listID: UUID) async throws -> ShoppingList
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

}
