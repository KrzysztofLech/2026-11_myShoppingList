import Foundation
import Testing

@testable import MyList

@MainActor
struct ListDetailViewModelTests {

	/// Zaślepka serwisu list, która przy tworzeniu pod-listy zwraca nową pod-listę albo rzuca błąd.
	private struct ListsDataServiceStub: ListsDataService {

		var error: (any Error)?

		func mainLists() async throws -> [ShoppingList] {
			[]
		}

		func createList(name: String) async throws -> ShoppingList {
			ShoppingList(name: name, createdAt: Date())
		}

		func deleteList(id: UUID) async throws {}

		func createSublist(name: String, listID: UUID) async throws -> ShoppingList {
			if let error {
				throw error
			}
			return ShoppingList(name: name, createdAt: Date())
		}

	}

	private let list = ShoppingList.samples[0]

	@Test func showsMainListItemsWhenNoSublistSelected() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())

		#expect(viewModel.selectedSublistID == nil)
		#expect(viewModel.items == list.items)
		#expect(viewModel.sublists == list.sublists)
	}

	@Test func tappingSublistShowsItsItems() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		let sublist = list.sublists[0]

		viewModel.sublistTapped(sublist)

		#expect(viewModel.isSelected(sublist))
		#expect(viewModel.items == sublist.items)
	}

	@Test func tappingOtherSublistChangesSelection() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		let first = list.sublists[0]
		let second = list.sublists[1]

		viewModel.sublistTapped(first)
		viewModel.sublistTapped(second)

		#expect(!viewModel.isSelected(first))
		#expect(viewModel.isSelected(second))
		#expect(viewModel.items == second.items)
	}

	@Test func tappingSelectedSublistDeselectsIt() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		let sublist = list.sublists[0]

		viewModel.sublistTapped(sublist)
		viewModel.sublistTapped(sublist)

		#expect(viewModel.selectedSublistID == nil)
		#expect(viewModel.items == list.items)
	}

	@Test func selectingEmptySublistShowsNoItems() {
		let emptySublist = ShoppingList(name: "Pusta", createdAt: Date())
		let listWithEmptySublist = ShoppingList(
			name: "Zakupy",
			createdAt: Date(),
			items: list.items,
			sublists: [emptySublist]
		)
		let viewModel = ListDetailViewModel(list: listWithEmptySublist, listsDataService: ListsDataServiceStub())

		viewModel.sublistTapped(emptySublist)

		#expect(viewModel.items.isEmpty)
	}

	// MARK: - Dodawanie pod-listy

	@Test func addSublistTappedShowsEmptyNewSublistAlert() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		viewModel.newSublistName = "Stara nazwa"

		viewModel.addSublistTapped()

		#expect(viewModel.isNewSublistAlertPresented)
		#expect(viewModel.newSublistName.isEmpty)
	}

	@Test func createSublistAppendsTrimmedSublistToViewModelAndService() async throws {
		let service = ListsDataServiceImp()
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
		viewModel.newSublistName = "  Biedronka  "

		await viewModel.createSublist()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.sublists.count == list.sublists.count + 1)
		#expect(viewModel.sublists.last?.name == "Biedronka")
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func createSublistWithBlankNameDoesNothing() async {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		viewModel.newSublistName = "   "

		await viewModel.createSublist()

		#expect(viewModel.sublists == list.sublists)
	}

	@Test func failedCreatingKeepsSublists() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.listNotFound(id: list.id))
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
		viewModel.newSublistName = "Biedronka"

		await viewModel.createSublist()

		#expect(viewModel.sublists == list.sublists)
	}

}
