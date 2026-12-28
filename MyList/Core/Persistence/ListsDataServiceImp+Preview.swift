import Foundation

/// Serwis list na magazynie w pamięci dla podglądów. Plik jest w głównym targecie, bo `#Preview` są kompilowane
/// także przy archiwizacji, a odwołanie do kodu z Preview Content psuje build wydania.

// MARK: - Podglądy

nonisolated extension ListsDataServiceImp {

	/// Wspólny serwis z przykładowymi listami, tworzony raz dla wszystkich podglądów.
	static let preview = preview()

	/// Nowy serwis na magazynie w pamięci z podanymi listami; przy błędzie – z pustym magazynem.
	static func preview(lists: [ShoppingList] = ShoppingList.samples) -> ListsDataServiceImp {
		let persistence = PersistenceController(inMemory: true)
		do {
			try persistence.loadStores()
			try persistence.insert(lists)
		} catch {
			AppLogger.error("Preview: preparing sample data failed: \(error)")
		}
		return ListsDataServiceImp(persistence: persistence)
	}

}
