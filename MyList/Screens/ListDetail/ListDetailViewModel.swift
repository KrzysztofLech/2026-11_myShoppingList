import Foundation
import Observation

/// Stan ekranu detali listy

@MainActor
@Observable
final class ListDetailViewModel {

	private(set) var list: ShoppingList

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

	/// Czy pokazać popup z polem na nazwę nowej pod-listy.
	var isNewSublistAlertPresented = false

	/// Nazwa wpisywana w popupie nowej pod-listy.
	var newSublistName = ""

	private let listsDataService: any ListsDataService

	init(list: ShoppingList, listsDataService: any ListsDataService) {
		self.list = list
		self.listsDataService = listsDataService
	}

	// MARK: - Pod-listy

	func isSelected(_ sublist: ShoppingList) -> Bool {
		sublist.id == selectedSublistID
	}

	/// Wybiera pod-listę; ponowne dotknięcie wybranej pod-listy odznacza ją i przywraca pozycje listy głównej.
	func sublistTapped(_ sublist: ShoppingList) {
		selectedSublistID = isSelected(sublist) ? nil : sublist.id
	}

	// MARK: - Dodawanie pod-listy

	func addSublistTapped() {
		newSublistName = ""
		isNewSublistAlertPresented = true
	}

	func createSublist() async {
		let name = newSublistName.trimmingCharacters(in: .whitespacesAndNewlines)

		guard !name.isEmpty else { return }

		do {
			let sublist = try await listsDataService.createSublist(name: name, listID: list.id)
			list.sublists.append(sublist)
		} catch {
			AppLogger.error("Creating sublist failed: \(error)")
		}
	}

}
