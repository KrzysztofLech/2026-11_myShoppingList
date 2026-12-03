import Foundation

/// Dostarcza listy zakupów.

// MARK: - Protokół

nonisolated protocol ListsDataService: Sendable {
	func mainLists() async throws -> [ShoppingList]

	/// Usuwa listę główną razem z jej pod-listami i pozycjami.
	func deleteList(id: UUID) async throws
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

	func deleteList(id: UUID) async throws {
		guard let index = lists.firstIndex(where: { $0.id == id }) else {
			throw ListsDataServiceError.listNotFound(id: id)
		}

		lists.remove(at: index)
	}

}
