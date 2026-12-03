import Foundation
import Testing

@testable import MyList

struct ListsDataServiceImpTests {

	@Test func mainListsReturnSampleLists() async throws {
		let service = ListsDataServiceImp()

		let lists = try await service.mainLists()

		#expect(lists == ShoppingList.samples)
	}

	@Test func deleteListRemovesOnlyThatList() async throws {
		let service = ListsDataServiceImp()

		try await service.deleteList(id: ShoppingList.samples[0].id)

		let lists = try await service.mainLists()
		#expect(lists == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func deletingMissingListThrowsListNotFound() async {
		let service = ListsDataServiceImp()
		let missingID = UUID()

		await #expect {
			try await service.deleteList(id: missingID)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else {
				return false
			}

			return id == missingID
		}
	}

}
