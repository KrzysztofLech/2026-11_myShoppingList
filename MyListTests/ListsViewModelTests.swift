import Foundation
import Testing

@testable import MyList

@MainActor
struct ListsViewModelTests {

	/// Zaślepka serwisu list z kontrolowanymi listami lub błędem pobierania.
	private struct ListsDataServiceStub: ListsDataService {

		var error: (any Error)?
		var lists: [ShoppingList] = []

		func mainLists() async throws -> [ShoppingList] {
			if let error {
				throw error
			}
			return lists
		}

		func deleteList(id: UUID) async throws {
			if let error {
				throw error
			}
		}

	}

	/// Zaślepka serwisu list, której błędy pobierania i usuwania można włączyć w trakcie testu.
	private actor ChangingListsDataServiceStub: ListsDataService {

		private let lists: [ShoppingList]
		private var error: (any Error)?
		private var deleteError: (any Error)?

		init(lists: [ShoppingList]) {
			self.lists = lists
		}

		func setError(_ error: any Error) {
			self.error = error
		}

		func setDeleteError(_ error: any Error) {
			deleteError = error
		}

		func mainLists() async throws -> [ShoppingList] {
			if let error {
				throw error
			}
			return lists
		}

		func deleteList(id: UUID) async throws {
			if let deleteError {
				throw deleteError
			}
		}

	}

	@Test func listsAreEmptyBeforeLoading() {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(lists: ShoppingList.samples))

		#expect(viewModel.lists.isEmpty)
	}

	@Test func loadListsTakesListsFromService() async {
		let lists = Array(ShoppingList.samples.prefix(2))
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(lists: lists))

		await viewModel.loadLists()

		#expect(viewModel.lists == lists)
	}

	@Test func failedLoadingLeavesListsEmpty() async {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(error: CancellationError()))

		await viewModel.loadLists()

		#expect(viewModel.lists.isEmpty)
	}

	@Test func failedReloadingKeepsPreviousLists() async {
		let service = ChangingListsDataServiceStub(lists: ShoppingList.samples)
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		await service.setError(CancellationError())
		await viewModel.loadLists()

		#expect(viewModel.lists == ShoppingList.samples)
	}

	@Test func addListTappedShowsEmptyNewListAlert() {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub())
		viewModel.newListName = "Apteka"

		viewModel.addListTapped()

		#expect(viewModel.isNewListAlertPresented)
		#expect(viewModel.newListName.isEmpty)
	}

	@Test func deleteListsRemovesListsFromViewModelAndService() async throws {
		let service = ListsDataServiceImp()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		await viewModel.deleteLists(at: IndexSet([0, 2]))

		let expected = [ShoppingList.samples[1]]
		#expect(viewModel.lists == expected)
		#expect(try await service.mainLists() == expected)
	}

	@Test func failedDeletingRestoresListsFromService() async {
		let service = ChangingListsDataServiceStub(lists: ShoppingList.samples)
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		await service.setDeleteError(CancellationError())
		await viewModel.deleteLists(at: IndexSet(integer: 0))

		#expect(viewModel.lists == ShoppingList.samples)
	}

}
