import Foundation

@testable import MyList

/// Serwis list na nowym magazynie w pamięci z podanymi listami – osobny dla każdego testu.
func makeListsDataService(lists: [ShoppingList] = ShoppingList.samples) throws -> ListsDataServiceImp {
	let persistence = PersistenceController(inMemory: true)
	try persistence.loadStores()
	try persistence.insert(lists)
	return ListsDataServiceImp(persistence: persistence)
}
