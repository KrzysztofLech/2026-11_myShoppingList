import Foundation
import Observation

/// Stan ekranu detali listy

@MainActor
@Observable
final class ListDetailViewModel {

	private(set) var list: ShoppingList

	/// Identyfikator wybranej sublisty; `nil`, gdy pokazywane są pozycje listy głównej.
	private(set) var selectedSublistID: UUID?

	/// Pozycje wybranej sublisty albo, gdy żadna nie jest wybrana, pozycje listy głównej.
	var items: [ShoppingItem] {
		selectedSublist?.items ?? list.items
	}

	/// Wybrana sublista; `nil`, gdy pokazywane są pozycje listy głównej.
	var selectedSublist: ShoppingList? {
		list.sublists.first { $0.id == selectedSublistID }
	}

	var sublists: [ShoppingList] {
		list.sublists
	}

	/// Czy pokazać popup z polem na nazwę nowej sublisty.
	var isNewSublistAlertPresented = false

	/// Nazwa wpisywana w popupie nowej sublisty.
	var newSublistName = ""

	/// Czy pokazać popup z polem na nową nazwę wybranej sublisty.
	var isRenameSublistAlertPresented = false

	/// Nazwa edytowana w popupie zmiany nazwy sublisty.
	var renamedSublistName = ""

	/// Czy pokazać alert z potwierdzeniem usunięcia wybranej sublisty.
	var isDeleteSublistAlertPresented = false

	/// Nazwa nowej pozycji wpisywana w polu na dole ekranu.
	var newItemName = ""

	/// Identyfikator ostatnio dodanej pozycji – widok przewija do niej listę.
	private(set) var lastAddedItemID: UUID?

	/// Nazwa listy, do której trafi nowa pozycja: wybranej sublisty albo listy głównej.
	var newItemTargetName: String {
		selectedSublist?.name ?? list.name
	}

	/// Czy wpisana nazwa pozwala dodać pozycję (niepusta po obcięciu spacji).
	var canAddItem: Bool {
		!newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}

	private let listsDataService: any ListsDataService

	init(list: ShoppingList, listsDataService: any ListsDataService) {
		self.list = list
		self.listsDataService = listsDataService
	}

	// MARK: - Sublisty

	func isSelected(_ sublist: ShoppingList) -> Bool {
		sublist.id == selectedSublistID
	}

	/// Wybiera sublistę; ponowne dotknięcie wybranej sublisty odznacza ją i przywraca pozycje listy głównej.
	func sublistTapped(_ sublist: ShoppingList) {
		selectedSublistID = isSelected(sublist) ? nil : sublist.id
	}

	/// Czy wybrana jest sublista – wtedy pasek nawigacji pokazuje przyciski usuwania i zmiany nazwy.
	var isSublistSelected: Bool {
		selectedSublistID != nil
	}

	// MARK: - Zmiana nazwy sublisty

	/// Użytkownik dotknął 'Zmień nazwę': pokazuje popup z aktualną nazwą wybranej sublisty.
	func renameSublistTapped() {
		guard let selectedSublist else { return }

		renamedSublistName = selectedSublist.name
		isRenameSublistAlertPresented = true
	}

	/// Użytkownik zatwierdził popup zmiany nazwy. Nazwa bez spacji na brzegach; pusta lub niezmieniona
	/// nazwa jest pomijana. Przy błędzie serwisu nazwa się nie zmienia.
	func renameSublist() async {
		let name = renamedSublistName.trimmingCharacters(in: .whitespacesAndNewlines)

		guard let selectedSublist, !name.isEmpty, name != selectedSublist.name else { return }

		do {
			try await listsDataService.renameSublist(id: selectedSublist.id, name: name, listID: list.id)
			guard let index = list.sublists.firstIndex(where: { $0.id == selectedSublist.id }) else { return }

			list.sublists[index].name = name
		} catch {
			AppLogger.error("Renaming sublist failed: \(error)")
		}
	}

	// MARK: - Usuwanie sublisty

	/// Użytkownik dotknął 'Usuń': pokazuje alert z potwierdzeniem usunięcia wybranej sublisty.
	func deleteSublistTapped() {
		guard selectedSublist != nil else { return }

		isDeleteSublistAlertPresented = true
	}

	/// Użytkownik potwierdził usunięcie. Sublista znika z paska, a ekran wraca do pozycji listy głównej.
	/// Przy błędzie serwisu sublisty się nie zmieniają.
	func confirmDeleteSublist() async {
		guard let selectedSublist else { return }

		do {
			try await listsDataService.deleteSublist(id: selectedSublist.id, listID: list.id)
			list.sublists.removeAll { $0.id == selectedSublist.id }
			selectedSublistID = nil
		} catch {
			AppLogger.error("Deleting sublist failed: \(error)")
		}
	}

	// MARK: - Dodawanie sublisty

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

	// MARK: - Dodawanie pozycji

	/// Pole nowej pozycji straciło fokus (klawiatura schowana) – wpisany, niedodany tekst jest porzucany.
	func newItemFieldDismissed() {
		newItemName = ""
	}

	/// Dodaje pozycję z pola na dole ekranu do wybranej sublisty albo listy głównej. Nazwa bez spacji
	/// na brzegach; pusta nazwa jest pomijana. Po sukcesie pole jest czyszczone, przy błędzie serwisu
	/// pozycje się nie zmieniają, a wpisany tekst zostaje w polu.
	func addItem() async {
		let name = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)

		guard !name.isEmpty else { return }

		// Cel zapamiętany przed wywołaniem serwisu – wybór sublisty może się zmienić w trakcie.
		let sublistID = selectedSublistID
		do {
			let item = try await listsDataService.createItem(name: name, listID: list.id, sublistID: sublistID)
			newItemName = ""
			if let sublistID {
				guard let index = list.sublists.firstIndex(where: { $0.id == sublistID }) else { return }

				list.sublists[index].items.append(item)
			} else {
				list.items.append(item)
			}
			lastAddedItemID = item.id
		} catch {
			AppLogger.error("Creating item failed: \(error)")
		}
	}

}
