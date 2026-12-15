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

	/// Nazwa wpisywana w polu na dole ekranu: nowej pozycji albo – w trybie edycji – edytowanej pozycji.
	var newItemName = ""

	/// Identyfikator pozycji edytowanej w polu na dole ekranu; `nil`, gdy pole służy do dodawania.
	private(set) var editingItemID: UUID?

	/// Czy pole na dole ekranu edytuje istniejącą pozycję.
	var isEditingItem: Bool {
		editingItemID != nil
	}

	/// Identyfikator ostatnio dodanej pozycji – widok przewija do niej listę.
	private(set) var lastAddedItemID: UUID?

	/// Nazwa listy, do której trafi nowa pozycja: wybranej sublisty albo listy głównej.
	var newItemTargetName: String {
		selectedSublist?.name ?? list.name
	}

	/// Czy wpisana nazwa pozwala dodać lub zapisać pozycję (niepusta po obcięciu spacji).
	var canSubmitItem: Bool {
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
		cancelItemEditing()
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

	/// Pole nowej pozycji straciło fokus (klawiatura schowana) – wpisany, niedodany tekst jest porzucany,
	/// a trwająca edycja pozycji przerwana bez zapisu.
	func newItemFieldDismissed() {
		cancelItemEditing()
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

	// MARK: - Edycja pozycji

	func isEditing(_ item: ShoppingItem) -> Bool {
		item.id == editingItemID
	}

	/// Użytkownik przytrzymał pozycję: pole na dole ekranu przechodzi w tryb edycji z jej aktualną nazwą.
	func itemLongPressed(_ item: ShoppingItem) {
		guard items.contains(where: { $0.id == item.id }) else { return }

		editingItemID = item.id
		newItemName = item.name
	}

	/// Zatwierdza pole na dole ekranu: zapisuje edytowaną pozycję albo dodaje nową.
	func submitItem() async {
		if isEditingItem {
			await saveEditedItem()
		} else {
			await addItem()
		}
	}

	/// Zapisuje nową nazwę edytowanej pozycji. Nazwa bez spacji na brzegach; pusta nazwa jest pomijana,
	/// a niezmieniona kończy edycję bez wywołania serwisu. Po sukcesie edycja się kończy i pole jest
	/// czyszczone; przy błędzie serwisu nazwa się nie zmienia, a edycja trwa dalej.
	func saveEditedItem() async {
		let name = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)

		guard let editingItemID, !name.isEmpty else { return }

		guard name != items.first(where: { $0.id == editingItemID })?.name else {
			cancelItemEditing()
			return
		}

		// Miejsce pozycji zapamiętane przed wywołaniem serwisu – wybór sublisty może się zmienić w trakcie.
		let sublistID = selectedSublistID
		do {
			let item = try await listsDataService.renameItem(
				id: editingItemID,
				name: name,
				listID: list.id,
				sublistID: sublistID
			)
			replace(item, sublistID: sublistID)
			cancelItemEditing()
		} catch {
			AppLogger.error("Renaming item failed: \(error)")
		}
	}

	// MARK: - Odhaczanie pozycji

	/// Użytkownik przesunął pozycję w prawo: odhacza ją albo cofa odhaczenie.
	/// Przy błędzie serwisu stan pozycji się nie zmienia.
	func itemSwipedRight(_ item: ShoppingItem) async {
		guard items.contains(where: { $0.id == item.id }) else { return }

		// Miejsce pozycji zapamiętane przed wywołaniem serwisu – wybór sublisty może się zmienić w trakcie.
		let sublistID = selectedSublistID
		do {
			let checkedItem = try await listsDataService.setItemChecked(
				!item.isChecked,
				id: item.id,
				listID: list.id,
				sublistID: sublistID
			)
			replace(checkedItem, sublistID: sublistID)
		} catch {
			AppLogger.error("Changing item checked state failed: \(error)")
		}
	}

	// MARK: - Usuwanie pozycji

	/// Użytkownik przesunął pozycję w lewo: usuwa ją. Usunięcie edytowanej pozycji kończy edycję.
	/// Przy błędzie serwisu pozycje się nie zmieniają.
	func itemSwipedLeft(_ item: ShoppingItem) async {
		guard items.contains(where: { $0.id == item.id }) else { return }

		// Miejsce pozycji zapamiętane przed wywołaniem serwisu – wybór sublisty może się zmienić w trakcie.
		let sublistID = selectedSublistID
		do {
			try await listsDataService.deleteItem(id: item.id, listID: list.id, sublistID: sublistID)
			removeItem(id: item.id, sublistID: sublistID)
			if isEditing(item) {
				cancelItemEditing()
			}
		} catch {
			AppLogger.error("Deleting item failed: \(error)")
		}
	}

	// MARK: - Pomocnicze

	/// Kończy tryb edycji i czyści pole.
	private func cancelItemEditing() {
		editingItemID = nil
		newItemName = ""
	}

	/// Usuwa pozycję z listy głównej albo ze wskazanej sublisty.
	private func removeItem(id: UUID, sublistID: UUID?) {
		if let sublistID {
			guard let sublistIndex = list.sublists.firstIndex(where: { $0.id == sublistID }) else { return }

			list.sublists[sublistIndex].items.removeAll { $0.id == id }
		} else {
			list.items.removeAll { $0.id == id }
		}
	}

	/// Podmienia pozycję o tym samym identyfikatorze w liście głównej albo we wskazanej subliście.
	private func replace(_ item: ShoppingItem, sublistID: UUID?) {
		if let sublistID {
			guard let sublistIndex = list.sublists.firstIndex(where: { $0.id == sublistID }),
				let index = list.sublists[sublistIndex].items.firstIndex(where: { $0.id == item.id })
			else { return }

			list.sublists[sublistIndex].items[index] = item
		} else {
			guard let index = list.items.firstIndex(where: { $0.id == item.id }) else { return }

			list.items[index] = item
		}
	}

}
