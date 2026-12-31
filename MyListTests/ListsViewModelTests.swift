import Foundation
import Testing

@testable import MyList

@MainActor
struct ListsViewModelTests {

	/// Zaślepka serwisu list z kontrolowanymi listami lub błędem pobierania.
	private struct ListsDataServiceStub: ListsDataService {

		var error: (any Error)?
		var lists: [ShoppingList] = []

		/// Wywoływane w trakcie pobierania list – pozwala sprawdzić stan ViewModelu w tej chwili.
		var onLoadLists: (@MainActor @Sendable () -> Void)?

		/// Zdarzenia zmian spoza aplikacji; `nil` – strumień od razu zakończony.
		var remoteChangesStream: AsyncStream<Void>?

		func mainLists() async throws -> [ShoppingList] {
			await onLoadLists?()
			if let error {
				throw error
			}
			return lists
		}

		func list(id: UUID) async throws -> ShoppingList {
			guard let list = lists.first(where: { $0.id == id }) else {
				throw ListsDataServiceError.listNotFound(id: id)
			}

			return list
		}

		func createList(name: String) async throws -> ShoppingList {
			if let error {
				throw error
			}
			return ShoppingList(name: name, createdAt: Date())
		}

		func moveLists(ids: [UUID], beforeListID: UUID?) async throws -> [ShoppingList] {
			if let error {
				throw error
			}
			return []
		}

		func renameList(id: UUID, name: String) async throws {
			if let error {
				throw error
			}
		}

		func deleteList(id: UUID) async throws {
			if let error {
				throw error
			}
		}

		func createSublist(name: String, listID: UUID) async throws -> ShoppingList {
			if let error {
				throw error
			}
			return ShoppingList(name: name, createdAt: Date())
		}

		func moveSublists(ids: [UUID], beforeSublistID: UUID?, listID: UUID) async throws -> [ShoppingList] {
			[]
		}

		func renameSublist(id: UUID, name: String, listID: UUID) async throws {}

		func deleteSublist(id: UUID, listID: UUID) async throws {}

		func createItem(name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			ShoppingItem(name: name, createdAt: Date(), updatedAt: Date())
		}

		func renameItem(id: UUID, name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			ShoppingItem(id: id, name: name, createdAt: Date(), updatedAt: Date())
		}

		func setItemChecked(_ isChecked: Bool, id: UUID, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			ShoppingItem(id: id, name: "", createdAt: Date(), updatedAt: Date(), isChecked: isChecked)
		}

		func deleteItem(id: UUID, listID: UUID, sublistID: UUID?) async throws {}

		func moveItems(
			ids: [UUID],
			beforeItemID: UUID?,
			listID: UUID,
			sublistID: UUID?
		) async throws -> [ShoppingItem] {
			[]
		}

		func remoteChanges() -> AsyncStream<Void> {
			remoteChangesStream ?? AsyncStream { $0.finish() }
		}

	}

	/// Zaślepka serwisu list, której błędy pobierania, zmiany nazwy, usuwania i przenoszenia można włączyć w trakcie testu.
	private actor ChangingListsDataServiceStub: ListsDataService {

		private let lists: [ShoppingList]
		private var error: (any Error)?
		private var deleteError: (any Error)?
		private var renameError: (any Error)?
		private var moveError: (any Error)?

		init(lists: [ShoppingList]) {
			self.lists = lists
		}

		func setError(_ error: any Error) {
			self.error = error
		}

		func setDeleteError(_ error: any Error) {
			deleteError = error
		}

		func setRenameError(_ error: any Error) {
			renameError = error
		}

		func setMoveError(_ error: any Error) {
			moveError = error
		}

		func mainLists() async throws -> [ShoppingList] {
			if let error {
				throw error
			}
			return lists
		}

		func list(id: UUID) async throws -> ShoppingList {
			guard let list = lists.first(where: { $0.id == id }) else {
				throw ListsDataServiceError.listNotFound(id: id)
			}

			return list
		}

		func createList(name: String) async throws -> ShoppingList {
			ShoppingList(name: name, createdAt: Date())
		}

		func moveLists(ids: [UUID], beforeListID: UUID?) async throws -> [ShoppingList] {
			if let moveError {
				throw moveError
			}
			return []
		}

		func renameList(id: UUID, name: String) async throws {
			if let renameError {
				throw renameError
			}
		}

		func deleteList(id: UUID) async throws {
			if let deleteError {
				throw deleteError
			}
		}

		func createSublist(name: String, listID: UUID) async throws -> ShoppingList {
			ShoppingList(name: name, createdAt: Date())
		}

		func moveSublists(ids: [UUID], beforeSublistID: UUID?, listID: UUID) async throws -> [ShoppingList] {
			[]
		}

		func renameSublist(id: UUID, name: String, listID: UUID) async throws {}

		func deleteSublist(id: UUID, listID: UUID) async throws {}

		func createItem(name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			ShoppingItem(name: name, createdAt: Date(), updatedAt: Date())
		}

		func renameItem(id: UUID, name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			ShoppingItem(id: id, name: name, createdAt: Date(), updatedAt: Date())
		}

		func setItemChecked(_ isChecked: Bool, id: UUID, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			ShoppingItem(id: id, name: "", createdAt: Date(), updatedAt: Date(), isChecked: isChecked)
		}

		func deleteItem(id: UUID, listID: UUID, sublistID: UUID?) async throws {}

		func moveItems(
			ids: [UUID],
			beforeItemID: UUID?,
			listID: UUID,
			sublistID: UUID?
		) async throws -> [ShoppingItem] {
			[]
		}

		nonisolated func remoteChanges() -> AsyncStream<Void> {
			AsyncStream { $0.finish() }
		}

	}

	/// Zapamiętuje, czy ViewModel sygnalizował pobieranie w chwili, gdy serwis pobierał listy.
	@MainActor
	private final class LoadingRecorder {

		var viewModel: ListsViewModel?
		private(set) var wasLoading = false

		func record() {
			wasLoading = viewModel?.isLoading ?? false
		}

	}

	// MARK: - Zmiany spoza aplikacji

	@Test func remoteChangeReloadsLists() async {
		let (changes, continuation) = AsyncStream.makeStream(of: Void.self)
		let service = ListsDataServiceStub(lists: ShoppingList.samples, remoteChangesStream: changes)
		let viewModel = ListsViewModel(listsDataService: service)
		continuation.yield()
		continuation.finish()

		await viewModel.observeRemoteChanges()

		#expect(viewModel.lists == ShoppingList.samples)
	}

	@Test func listsAreEmptyBeforeLoading() {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(lists: ShoppingList.samples))

		#expect(viewModel.lists.isEmpty)
		#expect(!viewModel.isLoading)
	}

	@Test func isLoadingOnlyWhileFetchingLists() async {
		let recorder = LoadingRecorder()
		let service = ListsDataServiceStub(lists: ShoppingList.samples, onLoadLists: { recorder.record() })
		let viewModel = ListsViewModel(listsDataService: service)
		recorder.viewModel = viewModel

		await viewModel.loadLists()

		#expect(recorder.wasLoading)
		#expect(!viewModel.isLoading)
	}

	@Test func failedLoadingEndsLoading() async {
		let recorder = LoadingRecorder()
		let service = ListsDataServiceStub(error: CancellationError(), onLoadLists: { recorder.record() })
		let viewModel = ListsViewModel(listsDataService: service)
		recorder.viewModel = viewModel

		await viewModel.loadLists()

		#expect(recorder.wasLoading)
		#expect(!viewModel.isLoading)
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

	@Test func createListAppendsTrimmedListToViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		viewModel.newListName = "  Warzywniak "
		await viewModel.createList()

		#expect(viewModel.lists.count == ShoppingList.samples.count + 1)
		#expect(viewModel.lists.last?.name == "Warzywniak")
		#expect(try await service.mainLists() == viewModel.lists)
	}

	@Test func createListWithBlankNameDoesNothing() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		viewModel.newListName = "   "
		await viewModel.createList()

		#expect(viewModel.lists == ShoppingList.samples)
		#expect(try await service.mainLists() == ShoppingList.samples)
	}

	@Test func failedCreatingKeepsLists() async {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(error: CancellationError()))

		viewModel.newListName = "Warzywniak"
		await viewModel.createList()

		#expect(viewModel.lists.isEmpty)
	}

	@Test func renameListTappedShowsAlertWithCurrentName() {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub())
		let list = ShoppingList.samples[0]

		viewModel.renameListTapped(list)

		#expect(viewModel.isRenameListAlertPresented)
		#expect(viewModel.renamedListName == list.name)
		#expect(viewModel.listPendingRename == list)
	}

	@Test func renameListSavesTrimmedNameInViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		viewModel.renameListTapped(ShoppingList.samples[0])
		viewModel.renamedListName = "  Warzywniak "
		await viewModel.renameList()

		#expect(viewModel.lists[0].name == "Warzywniak")
		#expect(try await service.mainLists() == viewModel.lists)
		#expect(viewModel.listPendingRename == nil)
	}

	@Test func renameListWithBlankNameDoesNothing() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		viewModel.renameListTapped(ShoppingList.samples[0])
		viewModel.renamedListName = "   "
		await viewModel.renameList()

		#expect(viewModel.lists == ShoppingList.samples)
		#expect(try await service.mainLists() == ShoppingList.samples)
	}

	@Test func cancelRenameListKeepsName() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		viewModel.renameListTapped(ShoppingList.samples[0])
		viewModel.renamedListName = "Warzywniak"
		viewModel.cancelRenameList()
		await viewModel.renameList()

		#expect(viewModel.lists == ShoppingList.samples)
		#expect(try await service.mainLists() == ShoppingList.samples)
		#expect(viewModel.listPendingRename == nil)
	}

	@Test func failedRenamingKeepsListName() async {
		let service = ChangingListsDataServiceStub(lists: ShoppingList.samples)
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		await service.setRenameError(CancellationError())
		viewModel.renameListTapped(ShoppingList.samples[0])
		viewModel.renamedListName = "Warzywniak"
		await viewModel.renameList()

		#expect(viewModel.lists == ShoppingList.samples)
	}

	@Test func deleteListTappedAsksForConfirmation() async throws {
		let viewModel = ListsViewModel(listsDataService: try makeListsDataService())
		await viewModel.loadLists()
		let list = ShoppingList.samples[0]

		viewModel.deleteListTapped(list)

		#expect(viewModel.isDeleteListAlertPresented)
		#expect(viewModel.listPendingDeletion == list)
		#expect(viewModel.lists == ShoppingList.samples)
	}

	@Test func confirmDeleteListRemovesListFromViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		viewModel.deleteListTapped(ShoppingList.samples[0])
		await viewModel.confirmDeleteList()

		let expected = Array(ShoppingList.samples.dropFirst())
		#expect(viewModel.lists == expected)
		#expect(try await service.mainLists() == expected)
		#expect(viewModel.listPendingDeletion == nil)
	}

	@Test func cancelDeleteListKeepsLists() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		viewModel.deleteListTapped(ShoppingList.samples[0])
		viewModel.cancelDeleteList()
		await viewModel.confirmDeleteList()

		#expect(viewModel.lists == ShoppingList.samples)
		#expect(try await service.mainLists() == ShoppingList.samples)
		#expect(viewModel.listPendingDeletion == nil)
	}

	@Test func failedDeletingRestoresListsFromService() async {
		let service = ChangingListsDataServiceStub(lists: ShoppingList.samples)
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()

		await service.setDeleteError(CancellationError())
		viewModel.deleteListTapped(ShoppingList.samples[0])
		await viewModel.confirmDeleteList()

		#expect(viewModel.lists == ShoppingList.samples)
	}

	// MARK: - Zmiana kolejności list

	@Test func canReorderListsOnlyWithAtLeastTwoLists() async {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(lists: [ShoppingList.samples[0]]))
		await viewModel.loadLists()
		#expect(!viewModel.canReorderLists)

		let viewModelWithLists = ListsViewModel(listsDataService: ListsDataServiceStub(lists: ShoppingList.samples))
		await viewModelWithLists.loadLists()
		#expect(viewModelWithLists.canReorderLists)
	}

	@Test func listsMovedShowsNewOrderAndSavesItInService() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()
		let lists = ShoppingList.samples

		await viewModel.listsMoved([lists[2].id], before: lists[0].id)

		#expect(viewModel.lists.map(\.id) == [lists[2].id, lists[0].id, lists[1].id])
		#expect(try await service.mainLists() == viewModel.lists)
	}

	@Test func listsMovedToEndPutsListsLast() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()
		let lists = ShoppingList.samples

		await viewModel.listsMoved([lists[0].id], before: nil)

		#expect(viewModel.lists.map(\.id) == [lists[1].id, lists[2].id, lists[0].id])
		#expect(try await service.mainLists() == viewModel.lists)
	}

	@Test func listsMovedToSamePlaceKeepsLists() async throws {
		let service = try makeListsDataService()
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()
		let lists = ShoppingList.samples

		await viewModel.listsMoved([lists[1].id], before: lists[2].id)

		#expect(viewModel.lists == lists)
		#expect(try await service.mainLists() == lists)
	}

	@Test func failedMovingRestoresPreviousOrder() async {
		let service = ChangingListsDataServiceStub(lists: ShoppingList.samples)
		let viewModel = ListsViewModel(listsDataService: service)
		await viewModel.loadLists()
		let lists = ShoppingList.samples

		await service.setMoveError(CancellationError())
		await viewModel.listsMoved([lists[2].id], before: lists[0].id)

		#expect(viewModel.lists == lists)
	}

	// MARK: - Detale listy

	@Test func listDetailViewModelGetsOnlyListID() {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(lists: ShoppingList.samples))
		let listID = ShoppingList.samples[1].id

		let detailViewModel = viewModel.makeListDetailViewModel(listID: listID)

		#expect(detailViewModel.listID == listID)
		#expect(detailViewModel.list == nil)
	}

	@Test func openListTappedNavigatesToListDetail() {
		let viewModel = ListsViewModel(listsDataService: ListsDataServiceStub(lists: ShoppingList.samples))
		let list = ShoppingList.samples[1]

		viewModel.openListTapped(list)

		#expect(viewModel.navigationPath == [list.id])
	}

}
