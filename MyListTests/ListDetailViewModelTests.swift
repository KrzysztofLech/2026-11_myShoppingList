import Foundation
import Synchronization
import Testing

@testable import MyList

@MainActor
struct ListDetailViewModelTests {

	/// Zaślepka serwisu list, która przy operacjach na sublistach i pozycjach kończy się sukcesem albo rzuca błąd.
	private struct ListsDataServiceStub: ListsDataService {

		var error: (any Error)?

		/// Lista zwracana przez `list(id:)`; jej pobranie udaje się także wtedy, gdy ustawiono `error`.
		var storedList = ShoppingList.samples[0]

		/// Wywoływane w trakcie pobierania listy – pozwala sprawdzić stan ViewModelu w tej chwili.
		var onLoadList: (@MainActor @Sendable () -> Void)?

		/// Wynik pobrania listy po zmianie spoza aplikacji; gdy ustawiony, zastępuje `storedList`.
		var remoteList: RemoteListState?

		/// Zdarzenia zmian spoza aplikacji; `nil` – strumień od razu zakończony.
		var remoteChangesStream: AsyncStream<Void>?

		func mainLists() async throws -> [ShoppingList] {
			[]
		}

		func list(id: UUID) async throws -> ShoppingList {
			await onLoadList?()
			if let result = remoteList?.result {
				return try result.get()
			}
			return storedList
		}

		func createList(name: String) async throws -> ShoppingList {
			ShoppingList(name: name, createdAt: Date())
		}

		func moveLists(ids: [UUID], beforeListID: UUID?) async throws -> [ShoppingList] {
			[]
		}

		func renameList(id: UUID, name: String) async throws {}

		func deleteList(id: UUID) async throws {}

		func createSublist(name: String, listID: UUID) async throws -> ShoppingList {
			if let error {
				throw error
			}
			return ShoppingList(name: name, createdAt: Date())
		}

		func moveSublists(ids: [UUID], beforeSublistID: UUID?, listID: UUID) async throws -> [ShoppingList] {
			if let error {
				throw error
			}
			return []
		}

		func renameSublist(id: UUID, name: String, listID: UUID) async throws {
			if let error {
				throw error
			}
		}

		func deleteSublist(id: UUID, listID: UUID) async throws {
			if let error {
				throw error
			}
		}

		func createItem(name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			if let error {
				throw error
			}
			// Jak w serwisie – nowa pozycja trafia na koniec, więc `sortOrder` większy od pozostałych.
			return ShoppingItem(name: name, sortOrder: .greatestFiniteMagnitude, createdAt: Date(), updatedAt: Date())
		}

		func renameItem(id: UUID, name: String, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			if let error {
				throw error
			}
			return ShoppingItem(id: id, name: name, createdAt: Date(), updatedAt: Date())
		}

		func setItemChecked(_ isChecked: Bool, id: UUID, listID: UUID, sublistID: UUID?) async throws -> ShoppingItem {
			if let error {
				throw error
			}
			return ShoppingItem(id: id, name: "", createdAt: Date(), updatedAt: Date(), isChecked: isChecked)
		}

		func deleteItem(id: UUID, listID: UUID, sublistID: UUID?) async throws {
			if let error {
				throw error
			}
		}

		func moveItems(
			ids: [UUID],
			beforeItemID: UUID?,
			listID: UUID,
			sublistID: UUID?
		) async throws -> [ShoppingItem] {
			if let error {
				throw error
			}
			return []
		}

		func remoteChanges() -> AsyncStream<Void> {
			remoteChangesStream ?? AsyncStream { $0.finish() }
		}

	}

	/// Lista „zmieniona poza aplikacją” – współdzielona przez kopie zaślepki, żeby test mógł ją ustawić
	/// po pierwszym pobraniu listy.
	private final class RemoteListState: Sendable {

		private let state = Mutex<Result<ShoppingList, ListsDataServiceError>?>(nil)

		var result: Result<ShoppingList, ListsDataServiceError>? {
			state.withLock { $0 }
		}

		func set(_ result: Result<ShoppingList, ListsDataServiceError>) {
			state.withLock { $0 = result }
		}

	}

	/// Zapamiętuje, czy ViewModel sygnalizował pobieranie w chwili, gdy serwis pobierał listę.
	@MainActor
	private final class LoadingRecorder {

		var viewModel: ListDetailViewModel?
		private(set) var wasLoading = false

		func record() {
			wasLoading = viewModel?.isLoading ?? false
		}

	}

	private let list = ShoppingList.samples[0]

	/// Tworzy ViewModel ekranu detali listy `list` i pobiera ją z serwisu – tak jak ekran po wejściu.
	private func makeViewModel(service: any ListsDataService = ListsDataServiceStub()) async -> ListDetailViewModel {
		let viewModel = ListDetailViewModel(listID: list.id, listsDataService: service)
		await viewModel.loadList()
		return viewModel
	}

	/// Strumień z jednym zdarzeniem zmiany spoza aplikacji, po którym się kończy.
	private func singleRemoteChange() -> AsyncStream<Void> {
		let (changes, continuation) = AsyncStream.makeStream(of: Void.self)
		continuation.yield()
		continuation.finish()
		return changes
	}

	// MARK: - Pobieranie listy

	@Test func listIsEmptyBeforeLoading() throws {
		let viewModel = ListDetailViewModel(listID: list.id, listsDataService: try makeListsDataService())

		#expect(viewModel.list == nil)
		#expect(!viewModel.isLoading)
		#expect(viewModel.title.isEmpty)
		#expect(viewModel.items.isEmpty)
		#expect(viewModel.sublists.isEmpty)
	}

	@Test func isLoadingOnlyWhileFetchingList() async {
		let recorder = LoadingRecorder()
		let service = ListsDataServiceStub(onLoadList: { recorder.record() })
		let viewModel = ListDetailViewModel(listID: list.id, listsDataService: service)
		recorder.viewModel = viewModel

		await viewModel.loadList()

		#expect(recorder.wasLoading)
		#expect(!viewModel.isLoading)
	}

	@Test func loadListFetchesListByIDFromService() async throws {
		let viewModel = ListDetailViewModel(listID: list.id, listsDataService: try makeListsDataService())

		await viewModel.loadList()

		#expect(viewModel.list == list)
		#expect(viewModel.title == list.name)
		#expect(viewModel.items == list.items)
		#expect(viewModel.sublists == list.sublists)
	}

	@Test func loadListShowsCurrentServiceData() async throws {
		let service = try makeListsDataService()
		let item = try await service.createItem(name: "Ser", listID: list.id, sublistID: nil)
		let viewModel = ListDetailViewModel(listID: list.id, listsDataService: service)

		await viewModel.loadList()

		#expect(viewModel.items.last == item)
	}

	@Test func failedLoadingLeavesNoList() async throws {
		let viewModel = ListDetailViewModel(listID: UUID(), listsDataService: try makeListsDataService())

		await viewModel.loadList()

		#expect(viewModel.list == nil)
		#expect(!viewModel.isLoading)
		#expect(viewModel.items.isEmpty)
		#expect(viewModel.sublists.isEmpty)
	}

	// MARK: - Sublisty

	@Test func showsMainListItemsWhenNoSublistSelected() async {
		let viewModel = await makeViewModel()

		#expect(viewModel.selectedSublistID == nil)
		#expect(viewModel.items == list.items)
		#expect(viewModel.sublists == list.sublists)
	}

	@Test func tappingSublistShowsItsItems() async {
		let viewModel = await makeViewModel()
		let sublist = list.sublists[0]

		viewModel.sublistTapped(sublist)

		#expect(viewModel.isSelected(sublist))
		#expect(viewModel.items == sublist.items)
	}

	@Test func tappingOtherSublistChangesSelection() async {
		let viewModel = await makeViewModel()
		let first = list.sublists[0]
		let second = list.sublists[1]

		viewModel.sublistTapped(first)
		viewModel.sublistTapped(second)

		#expect(!viewModel.isSelected(first))
		#expect(viewModel.isSelected(second))
		#expect(viewModel.items == second.items)
	}

	@Test func tappingSelectedSublistDeselectsIt() async {
		let viewModel = await makeViewModel()
		let sublist = list.sublists[0]

		viewModel.sublistTapped(sublist)
		viewModel.sublistTapped(sublist)

		#expect(viewModel.selectedSublistID == nil)
		#expect(viewModel.items == list.items)
	}

	@Test func selectingEmptySublistShowsNoItems() async {
		let emptySublist = ShoppingList(name: "Pusta", createdAt: Date())
		let listWithEmptySublist = ShoppingList(
			name: "Zakupy",
			createdAt: Date(),
			items: list.items,
			sublists: [emptySublist]
		)
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: listWithEmptySublist))

		viewModel.sublistTapped(emptySublist)

		#expect(viewModel.items.isEmpty)
	}

	// MARK: - Dodawanie sublisty

	@Test func addSublistTappedShowsEmptyNewSublistAlert() async {
		let viewModel = await makeViewModel()
		viewModel.newSublistName = "Stara nazwa"

		viewModel.addSublistTapped()

		#expect(viewModel.isNewSublistAlertPresented)
		#expect(viewModel.newSublistName.isEmpty)
	}

	@Test func createSublistAppendsTrimmedSublistToViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		viewModel.newSublistName = "  Biedronka  "

		await viewModel.createSublist()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.sublists.count == list.sublists.count + 1)
		#expect(viewModel.sublists.last?.name == "Biedronka")
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func createSublistSelectsNewSublistWithNoItems() async throws {
		let viewModel = await makeViewModel(service: try makeListsDataService())
		viewModel.sublistTapped(list.sublists[0])
		viewModel.itemDoubleTapped(list.sublists[0].items[0])
		viewModel.newSublistName = "Biedronka"

		await viewModel.createSublist()

		let newSublist = try #require(viewModel.sublists.last)
		#expect(viewModel.isSelected(newSublist))
		#expect(viewModel.items.isEmpty)
		#expect(!viewModel.isEditingItem)
	}

	@Test func createSublistWithBlankNameDoesNothing() async {
		let viewModel = await makeViewModel()
		viewModel.newSublistName = "   "

		await viewModel.createSublist()

		#expect(viewModel.sublists == list.sublists)
	}

	@Test func failedCreatingKeepsSublists() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.listNotFound(id: list.id))
		let viewModel = await makeViewModel(service: service)
		viewModel.newSublistName = "Biedronka"

		await viewModel.createSublist()

		#expect(viewModel.sublists == list.sublists)
		#expect(viewModel.selectedSublistID == nil)
	}

	// MARK: - Zmiana kolejności sublist

	@Test func canReorderSublistsOnlyWithAtLeastTwoSublists() async {
		let date = Date()
		let oneSublistList = ShoppingList(
			name: "Zakupy",
			createdAt: date,
			sublists: [ShoppingList(name: "Lidl", createdAt: date)]
		)
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: oneSublistList))
		#expect(!viewModel.canReorderSublists)

		#expect(await makeViewModel().canReorderSublists)
	}

	@Test func movingSublistReordersSublistsInViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublists = list.sublists

		await viewModel.sublistsMoved([sublists[1].id], before: sublists[0].id)

		let serviceList = try await service.list(id: list.id)
		#expect(viewModel.sublists.map(\.id) == [sublists[1].id, sublists[0].id])
		#expect(serviceList.sublists == viewModel.sublists)
		#expect(viewModel.items == list.items)
	}

	@Test func movingSublistToEndPutsItLast() async {
		let viewModel = await makeViewModel()
		let sublists = list.sublists

		await viewModel.sublistsMoved([sublists[0].id], before: nil)

		#expect(viewModel.sublists.map(\.id) == [sublists[1].id, sublists[0].id])
	}

	@Test func movingSublistKeepsSelection() async {
		let viewModel = await makeViewModel()
		let sublists = list.sublists
		viewModel.sublistTapped(sublists[0])

		await viewModel.sublistsMoved([sublists[0].id], before: nil)

		#expect(viewModel.selectedSublistID == sublists[0].id)
		#expect(viewModel.items == sublists[0].items)
	}

	@Test func droppingSublistInSamePlaceKeepsSublists() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublists = list.sublists

		await viewModel.sublistsMoved([sublists[0].id], before: sublists[1].id)

		#expect(viewModel.sublists == sublists)
		#expect(try await service.list(id: list.id).sublists == sublists)
	}

	@Test func failedMovingSublistRestoresOrder() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.sublistNotFound(id: list.sublists[0].id))
		let viewModel = await makeViewModel(service: service)

		await viewModel.sublistsMoved([list.sublists[0].id], before: nil)

		#expect(viewModel.sublists == list.sublists)
	}

	@Test func sublistsAreShownInSortOrder() async {
		let date = Date()
		let first = ShoppingList(name: "Lidl", createdAt: date, sortOrder: 1)
		let second = ShoppingList(name: "Dino", createdAt: date, sortOrder: 0.5)
		let unsortedList = ShoppingList(name: "Zakupy", createdAt: date, sublists: [first, second])
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: unsortedList))

		#expect(viewModel.sublists == [second, first])
	}

	// MARK: - Zmiana nazwy sublisty

	@Test func renameSublistTappedShowsAlertWithCurrentName() async {
		let viewModel = await makeViewModel()
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)

		viewModel.renameSublistTapped()

		#expect(viewModel.isRenameSublistAlertPresented)
		#expect(viewModel.renamedSublistName == sublist.name)
	}

	@Test func renameSublistTappedWithoutSelectionDoesNothing() async {
		let viewModel = await makeViewModel()

		viewModel.renameSublistTapped()

		#expect(!viewModel.isRenameSublistAlertPresented)
	}

	@Test func renameSublistSavesTrimmedNameInViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)
		viewModel.renamedSublistName = "  Biedronka  "

		await viewModel.renameSublist()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.selectedSublist?.name == "Biedronka")
		#expect(viewModel.isSelected(sublist))
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func renameSublistWithBlankNameDoesNothing() async {
		let viewModel = await makeViewModel()
		viewModel.sublistTapped(list.sublists[0])
		viewModel.renamedSublistName = "   "

		await viewModel.renameSublist()

		#expect(viewModel.sublists == list.sublists)
	}

	@Test func failedRenamingKeepsSublistName() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.listNotFound(id: list.id))
		let viewModel = await makeViewModel(service: service)
		viewModel.sublistTapped(list.sublists[0])
		viewModel.renamedSublistName = "Biedronka"

		await viewModel.renameSublist()

		#expect(viewModel.sublists == list.sublists)
	}

	// MARK: - Usuwanie sublisty

	@Test func deleteSublistTappedShowsConfirmation() async {
		let viewModel = await makeViewModel()
		viewModel.sublistTapped(list.sublists[0])

		viewModel.deleteSublistTapped()

		#expect(viewModel.isDeleteSublistAlertPresented)
	}

	@Test func deleteSublistTappedWithoutSelectionDoesNothing() async {
		let viewModel = await makeViewModel()

		viewModel.deleteSublistTapped()

		#expect(!viewModel.isDeleteSublistAlertPresented)
	}

	@Test func confirmDeleteSublistRemovesItAndShowsMainListItems() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)

		await viewModel.confirmDeleteSublist()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.sublists == Array(list.sublists.dropFirst()))
		#expect(viewModel.selectedSublistID == nil)
		#expect(viewModel.items == list.items)
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func failedDeletingKeepsSublistsAndSelection() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.listNotFound(id: list.id))
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)

		await viewModel.confirmDeleteSublist()

		#expect(viewModel.sublists == list.sublists)
		#expect(viewModel.isSelected(sublist))
	}

	// MARK: - Dodawanie pozycji

	@Test func newItemTargetIsMainListOrSelectedSublist() async {
		let viewModel = await makeViewModel()
		let sublist = list.sublists[0]

		#expect(viewModel.newItemTargetName == list.name)

		viewModel.sublistTapped(sublist)

		#expect(viewModel.newItemTargetName == sublist.name)
	}

	@Test func canSubmitItemOnlyWithNonBlankName() async {
		let viewModel = await makeViewModel()

		#expect(!viewModel.canSubmitItem)

		viewModel.newItemName = "   "
		#expect(!viewModel.canSubmitItem)

		viewModel.newItemName = " Ser "
		#expect(viewModel.canSubmitItem)
	}

	@Test func addItemAppendsTrimmedItemToMainListAndClearsField() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		viewModel.newItemName = "  Ser  "

		await viewModel.addItem()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items.count == list.items.count + 1)
		#expect(viewModel.items.last?.name == "Ser")
		#expect(viewModel.newItemName.isEmpty)
		#expect(serviceList.items == viewModel.items)
		#expect(viewModel.lastAddedItemID == viewModel.items.last?.id)
	}

	@Test func addItemAppendsItemToSelectedSublistOnly() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)
		viewModel.newItemName = "Ser"

		await viewModel.addItem()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items.count == sublist.items.count + 1)
		#expect(viewModel.items.last?.name == "Ser")
		#expect(viewModel.list?.items == list.items)
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func addItemWithBlankNameDoesNothing() async {
		let viewModel = await makeViewModel()
		viewModel.newItemName = "   "

		await viewModel.addItem()

		#expect(viewModel.items == list.items)
	}

	@Test func failedAddingKeepsItemsAndTypedName() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.listNotFound(id: list.id))
		let viewModel = await makeViewModel(service: service)
		viewModel.newItemName = "Ser"

		await viewModel.addItem()

		#expect(viewModel.items == list.items)
		#expect(viewModel.newItemName == "Ser")
		#expect(viewModel.lastAddedItemID == nil)
	}

	@Test func dismissingNewItemFieldClearsTypedName() async {
		let viewModel = await makeViewModel()
		viewModel.newItemName = "Ser"

		viewModel.newItemFieldDismissed()

		#expect(viewModel.newItemName.isEmpty)
		#expect(viewModel.items == list.items)
	}

	// MARK: - Edycja pozycji

	@Test func doubleTapStartsEditingWithItemName() async {
		let viewModel = await makeViewModel()
		let item = list.items[0]

		viewModel.itemDoubleTapped(item)

		#expect(viewModel.isEditingItem)
		#expect(viewModel.isEditing(item))
		#expect(!viewModel.isEditing(list.items[1]))
		#expect(viewModel.newItemName == item.name)
	}

	@Test func doubleTapOnItemNotShownDoesNothing() async {
		let viewModel = await makeViewModel()

		viewModel.itemDoubleTapped(ShoppingItem(name: "Obca", createdAt: Date(), updatedAt: Date()))

		#expect(!viewModel.isEditingItem)
		#expect(viewModel.newItemName.isEmpty)
	}

	@Test func saveEditedItemRenamesMainListItemInViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let item = list.items[0]
		viewModel.itemDoubleTapped(item)
		viewModel.newItemName = "  Ser żółty  "

		await viewModel.submitItem()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items.count == list.items.count)
		#expect(viewModel.items[0].id == item.id)
		#expect(viewModel.items[0].name == "Ser żółty")
		#expect(serviceList.items == viewModel.items)
		#expect(!viewModel.isEditingItem)
		#expect(viewModel.newItemName.isEmpty)
	}

	@Test func saveEditedItemRenamesItemInSelectedSublistOnly() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)
		viewModel.itemDoubleTapped(sublist.items[0])
		viewModel.newItemName = "Ser"

		await viewModel.submitItem()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items[0].name == "Ser")
		#expect(viewModel.list?.items == list.items)
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func saveEditedItemWithBlankNameKeepsEditing() async {
		let viewModel = await makeViewModel()
		viewModel.itemDoubleTapped(list.items[0])
		viewModel.newItemName = "   "

		await viewModel.saveEditedItem()

		#expect(viewModel.items == list.items)
		#expect(viewModel.isEditingItem)
	}

	@Test func saveEditedItemWithUnchangedNameEndsEditing() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.itemNotFound(id: list.items[0].id))
		let viewModel = await makeViewModel(service: service)
		viewModel.itemDoubleTapped(list.items[0])

		await viewModel.saveEditedItem()

		#expect(viewModel.items == list.items)
		#expect(!viewModel.isEditingItem)
		#expect(viewModel.newItemName.isEmpty)
	}

	@Test func failedSavingKeepsItemNameAndEditing() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.itemNotFound(id: list.items[0].id))
		let viewModel = await makeViewModel(service: service)
		viewModel.itemDoubleTapped(list.items[0])
		viewModel.newItemName = "Ser"

		await viewModel.saveEditedItem()

		#expect(viewModel.items == list.items)
		#expect(viewModel.isEditing(list.items[0]))
		#expect(viewModel.newItemName == "Ser")
	}

	@Test func dismissingFieldCancelsEditing() async {
		let viewModel = await makeViewModel()
		viewModel.itemDoubleTapped(list.items[0])

		viewModel.newItemFieldDismissed()

		#expect(!viewModel.isEditingItem)
		#expect(viewModel.newItemName.isEmpty)
	}

	@Test func changingSublistCancelsEditing() async {
		let viewModel = await makeViewModel()
		viewModel.itemDoubleTapped(list.items[0])

		viewModel.sublistTapped(list.sublists[0])

		#expect(!viewModel.isEditingItem)
		#expect(viewModel.newItemName.isEmpty)
	}

	@Test func submitItemWithoutEditingAddsItem() async {
		let viewModel = await makeViewModel()
		viewModel.newItemName = "Ser"

		await viewModel.submitItem()

		#expect(viewModel.items.count == list.items.count + 1)
		#expect(viewModel.items.last?.name == "Ser")
	}


	// MARK: - Odhaczanie pozycji

	@Test func swipingUncheckedMainListItemChecksItInViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let item = try #require(list.items.first { !$0.isChecked })

		await viewModel.itemSwipedRight(item)

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		let checkedItem = try #require(viewModel.items.first { $0.id == item.id })
		#expect(checkedItem.isChecked)
		#expect(checkedItem.checkedAt != nil)
		#expect(serviceList.items == viewModel.items)
	}

	@Test func swipingCheckedItemUnchecksIt() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let item = try #require(list.items.first { $0.isChecked })

		await viewModel.itemSwipedRight(item)

		let uncheckedItem = try #require(viewModel.items.first { $0.id == item.id })
		#expect(!uncheckedItem.isChecked)
		#expect(uncheckedItem.checkedAt == nil)
	}

	@Test func swipingSublistItemChangesOnlySelectedSublist() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[0]
		let item = sublist.items[0]
		viewModel.sublistTapped(sublist)

		await viewModel.itemSwipedRight(item)

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items[0].isChecked == !item.isChecked)
		#expect(viewModel.list?.items == list.items)
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func swipingItemNotShownDoesNothing() async {
		let viewModel = await makeViewModel()

		await viewModel.itemSwipedRight(ShoppingItem(name: "Obca", createdAt: Date(), updatedAt: Date()))

		#expect(viewModel.list == list)
	}

	@Test func failedCheckingKeepsItems() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.itemNotFound(id: list.items[0].id))
		let viewModel = await makeViewModel(service: service)

		await viewModel.itemSwipedRight(list.items[0])

		#expect(viewModel.items == list.items)
	}


	// MARK: - Usuwanie pozycji

	@Test func swipingLeftRemovesMainListItemFromViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let item = list.items[0]

		await viewModel.itemSwipedLeft(item)

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items == Array(list.items.dropFirst()))
		#expect(serviceList.items == viewModel.items)
		#expect(viewModel.sublists == list.sublists)
	}

	@Test func swipingLeftRemovesItemFromSelectedSublistOnly() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)

		await viewModel.itemSwipedLeft(sublist.items[0])

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items == Array(sublist.items.dropFirst()))
		#expect(viewModel.list?.items == list.items)
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func deletingEditedItemEndsEditing() async {
		let viewModel = await makeViewModel()
		viewModel.itemDoubleTapped(list.items[0])

		await viewModel.itemSwipedLeft(list.items[0])

		#expect(!viewModel.isEditingItem)
		#expect(viewModel.newItemName.isEmpty)
	}

	@Test func deletingOtherItemKeepsEditing() async {
		let viewModel = await makeViewModel()
		viewModel.itemDoubleTapped(list.items[0])

		await viewModel.itemSwipedLeft(list.items[1])

		#expect(viewModel.isEditing(list.items[0]))
		#expect(viewModel.newItemName == list.items[0].name)
	}

	@Test func swipingLeftItemNotShownDoesNothing() async {
		let viewModel = await makeViewModel()

		await viewModel.itemSwipedLeft(ShoppingItem(name: "Obca", createdAt: Date(), updatedAt: Date()))

		#expect(viewModel.list == list)
	}

	@Test func failedDeletingItemKeepsItems() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.itemNotFound(id: list.items[0].id))
		let viewModel = await makeViewModel(service: service)

		await viewModel.itemSwipedLeft(list.items[0])

		#expect(viewModel.items == list.items)
	}

	// MARK: - Zmiana kolejności pozycji

	@Test func canReorderItemsOnlyWithAtLeastTwoShownItems() async {
		let date = Date()
		let oneItemSublist = ShoppingList(
			name: "Lidl",
			createdAt: date,
			items: [ShoppingItem(name: "Masło", createdAt: date, updatedAt: date)]
		)
		let storedList = ShoppingList(name: "Zakupy", createdAt: date, items: list.items, sublists: [oneItemSublist])
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: storedList))
		#expect(viewModel.canReorderItems)

		viewModel.sublistTapped(oneItemSublist)
		#expect(!viewModel.canReorderItems)
	}

	@Test func movingItemReordersMainListInViewModelAndService() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let items = list.items

		await viewModel.itemsMoved([items[2].id], before: items[0].id)

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items.map(\.id) == [items[2].id, items[0].id, items[1].id])
		#expect(serviceList.items.sortedForDisplay() == viewModel.items)
		#expect(viewModel.sublists == list.sublists)
	}

	@Test func movingItemChangesOnlyItsSortOrder() async {
		let viewModel = await makeViewModel()
		let items = list.items

		await viewModel.itemsMoved([items[2].id], before: items[0].id)

		let moved = viewModel.items[0]
		#expect(moved.id == items[2].id)
		#expect(moved.sortOrder < items[0].sortOrder)
		#expect(Array(viewModel.items.dropFirst()) == [items[0], items[1]])
	}

	@Test func movingItemToEndPutsItLast() async {
		let viewModel = await makeViewModel()
		let items = list.items

		await viewModel.itemsMoved([items[0].id], before: nil)

		#expect(viewModel.items.map(\.id) == [items[1].id, items[2].id, items[0].id])
	}

	@Test func movingItemReordersSelectedSublistOnly() async throws {
		let service = try makeListsDataService()
		let viewModel = await makeViewModel(service: service)
		let sublist = list.sublists[1]
		viewModel.sublistTapped(sublist)

		await viewModel.itemsMoved([sublist.items[1].id], before: sublist.items[0].id)

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items.map(\.id) == [sublist.items[1].id, sublist.items[0].id])
		#expect(viewModel.list?.items == list.items)
		#expect(serviceList.sublists[1].items.sortedForDisplay() == viewModel.items)
	}

	@Test func droppingItemInSamePlaceKeepsItems() async {
		let viewModel = await makeViewModel()
		let items = list.items

		await viewModel.itemsMoved([items[0].id], before: items[1].id)

		#expect(viewModel.items == items)
	}

	@Test func failedMovingItemRestoresOrder() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.itemNotFound(id: list.items[0].id))
		let viewModel = await makeViewModel(service: service)

		await viewModel.itemsMoved([list.items[0].id], before: nil)

		#expect(viewModel.items == list.items)
	}

	@Test func itemsAreShownInSortOrder() async {
		let date = Date()
		let first = ShoppingItem(name: "A", sortOrder: 1, createdAt: date, updatedAt: date)
		let second = ShoppingItem(name: "B", sortOrder: 0.5, createdAt: date, updatedAt: date)
		let unsortedList = ShoppingList(name: "Zakupy", createdAt: date, items: [first, second])
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: unsortedList))

		#expect(viewModel.items == [second, first])
	}

	// MARK: - Liczniki pozycji w tytule

	/// Lista z jedną odhaczoną i jedną nieodhaczoną pozycją oraz sublistami z 3 (1 odhaczona) i 0 pozycjami.
	private func makeCountedList() -> ShoppingList {
		let date = Date()
		func item(_ name: String, isChecked: Bool) -> ShoppingItem {
			ShoppingItem(name: name, createdAt: date, updatedAt: date, isChecked: isChecked)
		}
		let sublist = ShoppingList(
			name: "Warzywa",
			createdAt: date,
			items: [item("Marchew", isChecked: false), item("Cebula", isChecked: true), item("Por", isChecked: false)]
		)
		let emptySublist = ShoppingList(name: "Pusta", createdAt: date)
		return ShoppingList(
			name: "Zakupy",
			createdAt: date,
			items: [item("Mleko", isChecked: false), item("Chleb", isChecked: true)],
			sublists: [sublist, emptySublist]
		)
	}

	@Test func countsAreZeroBeforeLoading() throws {
		let viewModel = ListDetailViewModel(listID: list.id, listsDataService: try makeListsDataService())

		#expect(viewModel.uncheckedItemsCount == 0)
		#expect(viewModel.totalItemsCount == 0)
		#expect(!viewModel.showsItemsCount)
	}

	@Test func countsSumMainListAndAllSublistsWhenNoSublistSelected() async {
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: makeCountedList()))

		#expect(viewModel.uncheckedItemsCount == 3)
		#expect(viewModel.totalItemsCount == 5)
		#expect(viewModel.showsItemsCount)
	}

	@Test func countsOnlySelectedSublistItems() async {
		let countedList = makeCountedList()
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: countedList))

		viewModel.sublistTapped(countedList.sublists[0])

		#expect(viewModel.uncheckedItemsCount == 2)
		#expect(viewModel.totalItemsCount == 3)
	}

	@Test func countsAreZeroForEmptySublist() async {
		let countedList = makeCountedList()
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: countedList))

		viewModel.sublistTapped(countedList.sublists[1])

		#expect(viewModel.uncheckedItemsCount == 0)
		#expect(viewModel.totalItemsCount == 0)
		#expect(!viewModel.showsItemsCount)
	}

	@Test func countsAreHiddenForListWithoutItems() async {
		let emptyList = ShoppingList(name: "Pusta", createdAt: Date())
		let viewModel = await makeViewModel(service: ListsDataServiceStub(storedList: emptyList))

		#expect(viewModel.totalItemsCount == 0)
		#expect(!viewModel.showsItemsCount)
	}

	@Test func checkingItemUpdatesCounts() async throws {
		let viewModel = await makeViewModel(service: try makeListsDataService())
		let item = try #require(list.items.first { !$0.isChecked })
		let uncheckedCount = viewModel.uncheckedItemsCount
		let totalCount = viewModel.totalItemsCount

		await viewModel.itemSwipedRight(item)

		#expect(viewModel.uncheckedItemsCount == uncheckedCount - 1)
		#expect(viewModel.totalItemsCount == totalCount)
	}


	// MARK: - Zmiany spoza aplikacji

	@Test func remoteChangeReloadsList() async {
		let remoteList = RemoteListState()
		let service = ListsDataServiceStub(remoteList: remoteList, remoteChangesStream: singleRemoteChange())
		let viewModel = await makeViewModel(service: service)
		var changedList = list
		changedList.name = "Zmieniona"
		remoteList.set(.success(changedList))

		await viewModel.observeRemoteChanges()

		#expect(viewModel.title == "Zmieniona")
		#expect(!viewModel.isListDeleted)
	}

	@Test func listDeletedOutsideAppSetsIsListDeleted() async {
		let remoteList = RemoteListState()
		let service = ListsDataServiceStub(remoteList: remoteList, remoteChangesStream: singleRemoteChange())
		let viewModel = await makeViewModel(service: service)
		remoteList.set(.failure(.listNotFound(id: list.id)))

		await viewModel.observeRemoteChanges()

		#expect(viewModel.isListDeleted)
		#expect(viewModel.list == list)
	}

	@Test func selectedSublistDeletedOutsideAppShowsMainListItems() async throws {
		let remoteList = RemoteListState()
		let service = ListsDataServiceStub(remoteList: remoteList, remoteChangesStream: singleRemoteChange())
		let viewModel = await makeViewModel(service: service)
		let sublist = try #require(list.sublists.first)
		viewModel.sublistTapped(sublist)
		var changedList = list
		changedList.sublists.removeAll { $0.id == sublist.id }
		remoteList.set(.success(changedList))

		await viewModel.observeRemoteChanges()

		#expect(!viewModel.isSublistSelected)
		#expect(viewModel.items == list.items.sortedForDisplay())
	}

	@Test func editedItemDeletedOutsideAppEndsEditing() async throws {
		let remoteList = RemoteListState()
		let service = ListsDataServiceStub(remoteList: remoteList, remoteChangesStream: singleRemoteChange())
		let viewModel = await makeViewModel(service: service)
		let item = try #require(viewModel.items.first)
		viewModel.itemDoubleTapped(item)
		var changedList = list
		changedList.items.removeAll { $0.id == item.id }
		remoteList.set(.success(changedList))

		await viewModel.observeRemoteChanges()

		#expect(!viewModel.isEditingItem)
		#expect(viewModel.newItemName.isEmpty)
	}

}
