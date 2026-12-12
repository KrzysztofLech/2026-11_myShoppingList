import Foundation
import Testing

@testable import MyList

struct ListsDataServiceImpTests {

	@Test func mainListsReturnSampleLists() async throws {
		let service = ListsDataServiceImp()

		let lists = try await service.mainLists()

		#expect(lists == ShoppingList.samples)
	}

	@Test func createListAppendsListAtEnd() async throws {
		let service = ListsDataServiceImp()

		let created = try await service.createList(name: "Warzywniak")

		let lists = try await service.mainLists()
		#expect(created.name == "Warzywniak")
		#expect(lists == ShoppingList.samples + [created])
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
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func createSublistAppendsSublistAtEndOfThatList() async throws {
		let service = ListsDataServiceImp()
		let parent = ShoppingList.samples[0]

		let created = try await service.createSublist(name: "Biedronka", listID: parent.id)

		let lists = try await service.mainLists()
		#expect(created.name == "Biedronka")
		#expect(lists[0].sublists == parent.sublists + [created])
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func creatingSublistInMissingListThrowsListNotFound() async {
		let service = ListsDataServiceImp()
		let missingID = UUID()

		await #expect {
			try await service.createSublist(name: "Biedronka", listID: missingID)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

}
