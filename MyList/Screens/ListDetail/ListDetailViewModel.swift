import Observation

/// Stan ekranu detali listy: lista przekazana z ekranu list, jej pozycje i pod-listy.

@MainActor
@Observable
final class ListDetailViewModel {

	let list: ShoppingList

	var items: [ShoppingItem] {
		list.items
	}

	var sublists: [ShoppingList] {
		list.sublists
	}

	init(list: ShoppingList) {
		self.list = list
	}

	// MARK: - Pod-listy

	func sublistTapped(_ sublist: ShoppingList) {
		AppLogger.info("UI: tapped sublist '\(sublist.name)'")
		// TODO(step-3): zastąpić pozycje listy głównej pozycjami wybranej pod-listy
	}

	func addSublistTapped() {
		AppLogger.info("UI: tapped 'Add Sublist'")
		// TODO(step-3): utworzyć nową pod-listę
	}

}
