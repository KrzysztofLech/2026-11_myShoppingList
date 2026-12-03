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

	}

	/// Zaślepka serwisu list, której błąd pobierania można włączyć w trakcie testu.
	private actor ChangingListsDataServiceStub: ListsDataService {

		private let lists: [ShoppingList]
		private var error: (any Error)?

		init(lists: [ShoppingList]) {
			self.lists = lists
		}

		func setError(_ error: any Error) {
			self.error = error
		}

		func mainLists() async throws -> [ShoppingList] {
			if let error {
				throw error
			}
			return lists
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

}
