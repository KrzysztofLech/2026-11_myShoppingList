import Testing

@testable import MyList

struct ListsDataServiceImpTests {

	@Test func mainListsReturnSampleLists() async throws {
		let service = ListsDataServiceImp()

		let lists = try await service.mainLists()

		#expect(lists == ShoppingList.samples)
	}

}
