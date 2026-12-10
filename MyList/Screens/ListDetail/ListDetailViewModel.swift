import Foundation
import Observation

/// Stan ekranu detali listy

@MainActor
@Observable
final class ListDetailViewModel {

	let list: ShoppingList

	/// Identyfikator wybranej pod-listy; `nil`, gdy pokazywane są pozycje listy głównej.
	private(set) var selectedSublistID: UUID?

	/// Pozycje wybranej pod-listy albo, gdy żadna nie jest wybrana, pozycje listy głównej.
	var items: [ShoppingItem] {
		let selectedSublist = list.sublists.first { $0.id == selectedSublistID }
		return selectedSublist?.items ?? list.items
	}

	var sublists: [ShoppingList] {
		list.sublists
	}

	init(list: ShoppingList) {
		self.list = list
	}

	// MARK: - Pod-listy

	func isSelected(_ sublist: ShoppingList) -> Bool {
		sublist.id == selectedSublistID
	}

	/// Wybiera pod-listę; ponowne dotknięcie wybranej pod-listy odznacza ją i przywraca pozycje listy głównej.
	func sublistTapped(_ sublist: ShoppingList) {
		selectedSublistID = isSelected(sublist) ? nil : sublist.id
	}

	func addSublistTapped() {
		AppLogger.info("UI: tapped 'Add Sublist'")
		// TODO(step-3): utworzyć nową pod-listę
	}

}
