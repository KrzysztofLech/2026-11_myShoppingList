import Foundation
import Testing

@testable import MyList

@MainActor
struct ListDetailViewModelTests {

	private let list = ShoppingList.samples[0]

	@Test func showsMainListItemsWhenNoSublistSelected() {
		let viewModel = ListDetailViewModel(list: list)

		#expect(viewModel.selectedSublistID == nil)
		#expect(viewModel.items == list.items)
		#expect(viewModel.sublists == list.sublists)
	}

	@Test func tappingSublistShowsItsItems() {
		let viewModel = ListDetailViewModel(list: list)
		let sublist = list.sublists[0]

		viewModel.sublistTapped(sublist)

		#expect(viewModel.isSelected(sublist))
		#expect(viewModel.items == sublist.items)
	}

	@Test func tappingOtherSublistChangesSelection() {
		let viewModel = ListDetailViewModel(list: list)
		let first = list.sublists[0]
		let second = list.sublists[1]

		viewModel.sublistTapped(first)
		viewModel.sublistTapped(second)

		#expect(!viewModel.isSelected(first))
		#expect(viewModel.isSelected(second))
		#expect(viewModel.items == second.items)
	}

	@Test func tappingSelectedSublistDeselectsIt() {
		let viewModel = ListDetailViewModel(list: list)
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
		let viewModel = ListDetailViewModel(list: listWithEmptySublist)

		viewModel.sublistTapped(emptySublist)

		#expect(viewModel.items.isEmpty)
	}

}
