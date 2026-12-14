import Foundation
import Testing

@testable import MyList

@MainActor
struct ListDetailViewModelTests {

	/// Zaślepka serwisu list, która przy operacjach na sublistach kończy się sukcesem albo rzuca błąd.
	private struct ListsDataServiceStub: ListsDataService {

		var error: (any Error)?

		func mainLists() async throws -> [ShoppingList] {
			[]
		}

		func createList(name: String) async throws -> ShoppingList {
			ShoppingList(name: name, createdAt: Date())
		}

		func renameList(id: UUID, name: String) async throws {}

		func deleteList(id: UUID) async throws {}

		func createSublist(name: String, listID: UUID) async throws -> ShoppingList {
			if let error {
				throw error
			}
			return ShoppingList(name: name, createdAt: Date())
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
			return ShoppingItem(name: name, createdAt: Date(), updatedAt: Date())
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

	// MARK: - Dodawanie sublisty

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

	// MARK: - Zmiana nazwy sublisty

	@Test func renameSublistTappedShowsAlertWithCurrentName() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)

		viewModel.renameSublistTapped()

		#expect(viewModel.isRenameSublistAlertPresented)
		#expect(viewModel.renamedSublistName == sublist.name)
	}

	@Test func renameSublistTappedWithoutSelectionDoesNothing() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())

		viewModel.renameSublistTapped()

		#expect(!viewModel.isRenameSublistAlertPresented)
	}

	@Test func renameSublistSavesTrimmedNameInViewModelAndService() async throws {
		let service = ListsDataServiceImp()
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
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
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		viewModel.sublistTapped(list.sublists[0])
		viewModel.renamedSublistName = "   "

		await viewModel.renameSublist()

		#expect(viewModel.sublists == list.sublists)
	}

	@Test func failedRenamingKeepsSublistName() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.listNotFound(id: list.id))
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
		viewModel.sublistTapped(list.sublists[0])
		viewModel.renamedSublistName = "Biedronka"

		await viewModel.renameSublist()

		#expect(viewModel.sublists == list.sublists)
	}

	// MARK: - Usuwanie sublisty

	@Test func deleteSublistTappedShowsConfirmation() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		viewModel.sublistTapped(list.sublists[0])

		viewModel.deleteSublistTapped()

		#expect(viewModel.isDeleteSublistAlertPresented)
	}

	@Test func deleteSublistTappedWithoutSelectionDoesNothing() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())

		viewModel.deleteSublistTapped()

		#expect(!viewModel.isDeleteSublistAlertPresented)
	}

	@Test func confirmDeleteSublistRemovesItAndShowsMainListItems() async throws {
		let service = ListsDataServiceImp()
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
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
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)

		await viewModel.confirmDeleteSublist()

		#expect(viewModel.sublists == list.sublists)
		#expect(viewModel.isSelected(sublist))
	}

	// MARK: - Dodawanie pozycji

	@Test func newItemTargetIsMainListOrSelectedSublist() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		let sublist = list.sublists[0]

		#expect(viewModel.newItemTargetName == list.name)

		viewModel.sublistTapped(sublist)

		#expect(viewModel.newItemTargetName == sublist.name)
	}

	@Test func canAddItemOnlyWithNonBlankName() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())

		#expect(!viewModel.canAddItem)

		viewModel.newItemName = "   "
		#expect(!viewModel.canAddItem)

		viewModel.newItemName = " Ser "
		#expect(viewModel.canAddItem)
	}

	@Test func addItemAppendsTrimmedItemToMainListAndClearsField() async throws {
		let service = ListsDataServiceImp()
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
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
		let service = ListsDataServiceImp()
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
		let sublist = list.sublists[0]
		viewModel.sublistTapped(sublist)
		viewModel.newItemName = "Ser"

		await viewModel.addItem()

		let serviceList = try #require(try await service.mainLists().first { $0.id == list.id })
		#expect(viewModel.items.count == sublist.items.count + 1)
		#expect(viewModel.items.last?.name == "Ser")
		#expect(viewModel.list.items == list.items)
		#expect(serviceList.sublists == viewModel.sublists)
	}

	@Test func addItemWithBlankNameDoesNothing() async {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		viewModel.newItemName = "   "

		await viewModel.addItem()

		#expect(viewModel.items == list.items)
	}

	@Test func failedAddingKeepsItemsAndTypedName() async {
		let service = ListsDataServiceStub(error: ListsDataServiceError.listNotFound(id: list.id))
		let viewModel = ListDetailViewModel(list: list, listsDataService: service)
		viewModel.newItemName = "Ser"

		await viewModel.addItem()

		#expect(viewModel.items == list.items)
		#expect(viewModel.newItemName == "Ser")
		#expect(viewModel.lastAddedItemID == nil)
	}

	@Test func dismissingNewItemFieldClearsTypedName() {
		let viewModel = ListDetailViewModel(list: list, listsDataService: ListsDataServiceStub())
		viewModel.newItemName = "Ser"

		viewModel.newItemFieldDismissed()

		#expect(viewModel.newItemName.isEmpty)
		#expect(viewModel.items == list.items)
	}

}
