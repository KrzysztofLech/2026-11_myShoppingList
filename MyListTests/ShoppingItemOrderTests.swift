import Foundation
import Testing

@testable import MyList

struct ShoppingItemOrderTests {

	private let date = Date()

	private func item(_ name: String, sortOrder: Double) -> ShoppingItem {
		ShoppingItem(name: name, sortOrder: sortOrder, createdAt: date, updatedAt: date)
	}

	/// Kolejność pozycji po zastosowaniu nowych `sortOrder`.
	private func reordered(_ items: [ShoppingItem], with sortOrders: [UUID: Double]) -> [String] {
		items
			.map { item in
				var item = item
				item.sortOrder = sortOrders[item.id] ?? item.sortOrder
				return item
			}
			.sortedForDisplay()
			.map(\.name)
	}

	// MARK: - Kolejność wyświetlania

	@Test func sortedForDisplayUsesSortOrderThenCreationDate() {
		let older = ShoppingItem(name: "Starsza", sortOrder: 1, createdAt: date, updatedAt: date)
		let newer = ShoppingItem(name: "Nowsza", sortOrder: 1, createdAt: date.addingTimeInterval(1), updatedAt: date)
		let first = item("Pierwsza", sortOrder: 0)

		#expect([newer, older, first].sortedForDisplay() == [first, older, newer])
	}

	@Test func nextSortOrderIsAfterLargest() {
		#expect([item("A", sortOrder: 3), item("B", sortOrder: 1)].nextSortOrder == 4)
		#expect([ShoppingItem]().nextSortOrder == 0)
	}

	// MARK: - Przenoszenie

	@Test func movingBetweenItemsSetsValueBetweenNeighbours() {
		let items = [item("A", sortOrder: 0), item("B", sortOrder: 1), item("C", sortOrder: 2)]

		let sortOrders = items.sortOrdersAfterMoving([items[2].id], before: items[1].id)

		#expect(sortOrders == [items[2].id: 0.5])
	}

	@Test func movingToStartSetsValueBeforeFirst() {
		let items = [item("A", sortOrder: 0), item("B", sortOrder: 1)]

		let sortOrders = items.sortOrdersAfterMoving([items[1].id], before: items[0].id)

		#expect(sortOrders == [items[1].id: -1])
	}

	@Test func movingToEndSetsValueAfterLast() {
		let items = [item("A", sortOrder: 0), item("B", sortOrder: 1)]

		let sortOrders = items.sortOrdersAfterMoving([items[0].id], before: nil)

		#expect(sortOrders == [items[0].id: 2])
	}

	@Test func movingSeveralItemsKeepsTheirOrder() {
		let items = [item("A", sortOrder: 0), item("B", sortOrder: 1), item("C", sortOrder: 2), item("D", sortOrder: 3)]

		let sortOrders = items.sortOrdersAfterMoving([items[3].id, items[0].id], before: items[2].id)

		#expect(sortOrders.count == 2)
		#expect(reordered(items, with: sortOrders) == ["B", "A", "D", "C"])
	}

	@Test func targetAmongMovedItemsUsesNextNotMovedItem() {
		let items = [item("A", sortOrder: 0), item("B", sortOrder: 1), item("C", sortOrder: 2)]

		let sortOrders = items.sortOrdersAfterMoving([items[0].id, items[1].id], before: items[1].id)

		#expect(reordered(items, with: sortOrders) == ["A", "B", "C"])
	}

	@Test func equalNeighbourValuesRenumberAllItems() {
		// Równe `sortOrder` – kolejność A, B wynika z daty utworzenia.
		let later = ShoppingItem(name: "B", sortOrder: 0, createdAt: date.addingTimeInterval(1), updatedAt: date)
		let items = [item("A", sortOrder: 0), later, item("C", sortOrder: 1)]

		let sortOrders = items.sortOrdersAfterMoving([items[2].id], before: items[1].id)

		#expect(reordered(items, with: sortOrders) == ["A", "C", "B"])
		#expect(Set(sortOrders.values) == [0, 1, 2])
	}

	@Test func unknownItemsAreIgnored() {
		let items = [item("A", sortOrder: 0)]

		#expect(items.sortOrdersAfterMoving([UUID()], before: nil).isEmpty)
	}

}
