import Foundation
import Observation

/// Stan ekranu detali listy

@MainActor
@Observable
final class ListDetailViewModel {

	/// Identyfikator wyświetlanej listy głównej – ekran dostaje tylko jego, a dane listy pobiera z serwisu.
	let listID: UUID

	/// Wyświetlana lista; `nil`, dopóki nie zostanie pobrana z serwisu.
	private(set) var list: ShoppingList?

	/// Czy trwa pobieranie listy z serwisu.
	private(set) var isLoading = false

	/// Czy lista została usunięta poza aplikacją (np. na innym urządzeniu) – widok wraca wtedy do ekranu list.
	private(set) var isListDeleted = false

	/// Tytuł ekranu – nazwa listy; pusty, dopóki lista nie zostanie pobrana.
	var title: String {
		list?.name ?? ""
	}

	/// Pozycje, których dotyczą liczniki w tytule: wybranej sublisty albo, gdy żadna nie jest wybrana,
	/// listy głównej razem ze wszystkimi sublistami.
	private var countedItems: [ShoppingItem] {
		if let selectedSublist {
			return selectedSublist.items
		}
		guard let list else { return [] }

		return list.items + list.sublists.flatMap(\.items)
	}

	/// Liczba nieodhaczonych pozycji – pierwsza liczba w tytule.
	var uncheckedItemsCount: Int {
		countedItems.count { !$0.isChecked }
	}

	/// Liczba wszystkich pozycji – druga liczba w tytule.
	var totalItemsCount: Int {
		countedItems.count
	}

	/// Czy pokazać liczniki w tytule – nie przy liście (lub wybranej subliście) bez pozycji
	/// ani przed pobraniem listy.
	var showsItemsCount: Bool {
		totalItemsCount > 0
	}

	/// Identyfikator wybranej sublisty; `nil`, gdy pokazywane są pozycje listy głównej.
	private(set) var selectedSublistID: UUID?

	/// Pozycje wybranej sublisty albo, gdy żadna nie jest wybrana, pozycje listy głównej – w kolejności
	/// według `sortOrder`.
	var items: [ShoppingItem] {
		(selectedSublist?.items ?? list?.items ?? []).sortedForDisplay()
	}

	/// Czy pozycje można przeciągać – dopiero przy co najmniej dwóch jest co przestawiać.
	var canReorderItems: Bool {
		items.count > 1
	}

	/// Wybrana sublista; `nil`, gdy pokazywane są pozycje listy głównej.
	var selectedSublist: ShoppingList? {
		list?.sublists.first { $0.id == selectedSublistID }
	}

	/// Sublisty listy głównej w kolejności według `sortOrder`.
	var sublists: [ShoppingList] {
		(list?.sublists ?? []).sortedForDisplay()
	}

	/// Czy sublisty można przeciągać – dopiero przy co najmniej dwóch jest co przestawiać.
	var canReorderSublists: Bool {
		sublists.count > 1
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
		selectedSublist?.name ?? title
	}

	/// Czy wpisana nazwa pozwala dodać lub zapisać pozycję (niepusta po obcięciu spacji).
	var canSubmitItem: Bool {
		!newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}

	private let listsDataService: any ListsDataService

	init(listID: UUID, listsDataService: any ListsDataService) {
		self.listID = listID
		self.listsDataService = listsDataService
	}

	// MARK: - Pobieranie listy

	/// Pobiera listę z serwisu; przy błędzie zostawia dotychczasowe dane.
	func loadList() async {
		isLoading = true
		defer { isLoading = false }

		do {
			list = try await listsDataService.list(id: listID)
		} catch {
			AppLogger.error("Loading list failed: \(error)")
		}
	}

	/// Nasłuchuje zmian danych spoza aplikacji (np. z iCloud) i po każdej ponownie pobiera listę.
	/// Działa do anulowania zadania, w którym zostało wywołane.
	func observeRemoteChanges() async {
		for await _ in listsDataService.remoteChanges() {
			await reloadListAfterRemoteChange()
		}
	}

	/// Pobiera listę zmienioną poza aplikacją. Gdy listy już nie ma, ustawia `isListDeleted`; gdy zniknęła
	/// wybrana sublista, wraca do pozycji listy głównej; gdy zniknęła edytowana pozycja, kończy edycję.
	private func reloadListAfterRemoteChange() async {
		do {
			list = try await listsDataService.list(id: listID)
		} catch ListsDataServiceError.listNotFound {
			AppLogger.warning("List \(listID) was deleted outside the app")
			isListDeleted = true
			return
		} catch {
			AppLogger.error("Reloading list after remote change failed: \(error)")
			return
		}

		if selectedSublistID != nil, selectedSublist == nil {
			selectedSublistID = nil
			cancelItemEditing()
		}
		if let editingItemID, !items.contains(where: { $0.id == editingItemID }) {
			cancelItemEditing()
		}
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

	// MARK: - Zmiana kolejności sublist

	/// Użytkownik przeciągnął sublisty w nowe miejsce paska: przed sublistę `beforeSublistID` albo – gdy jest
	/// `nil` – na koniec. Kolejność wynika z `sortOrder`, więc zmienia się tylko `sortOrder` przenoszonych
	/// sublist. Nowa kolejność widoczna od razu, żeby upuszczona sublista nie wracała na chwilę na stare miejsce;
	/// po sukcesie sublisty są podmieniane na zwrócone przez serwis, przy błędzie przywracana jest
	/// poprzednia kolejność.
	func sublistsMoved(_ ids: [UUID], before beforeSublistID: UUID?) async {
		guard !ids.isEmpty else { return }

		let previousSublists = sublists
		let sortOrders = previousSublists.sortOrdersAfterMoving(ids, before: beforeSublistID)
		let movedSublists = previousSublists.map { sublist in
			var sublist = sublist
			sublist.sortOrder = sortOrders[sublist.id] ?? sublist.sortOrder
			return sublist
		}

		// Upuszczenie w tym samym miejscu nie zmienia kolejności – bez wywołania serwisu.
		guard movedSublists.sortedForDisplay().map(\.id) != previousSublists.map(\.id) else { return }

		list?.sublists = movedSublists
		do {
			let changedSublists = try await listsDataService.moveSublists(
				ids: ids,
				beforeSublistID: beforeSublistID,
				listID: listID
			)
			for sublist in changedSublists {
				guard let index = list?.sublists.firstIndex(where: { $0.id == sublist.id }) else { continue }

				list?.sublists[index] = sublist
			}
		} catch {
			AppLogger.error("Moving sublists failed: \(error)")
			list?.sublists = previousSublists
		}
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
			try await listsDataService.renameSublist(id: selectedSublist.id, name: name, listID: listID)
			guard let index = list?.sublists.firstIndex(where: { $0.id == selectedSublist.id }) else { return }

			list?.sublists[index].name = name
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
			try await listsDataService.deleteSublist(id: selectedSublist.id, listID: listID)
			list?.sublists.removeAll { $0.id == selectedSublist.id }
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

	/// Tworzy sublistę z nazwą z popupu (bez spacji na brzegach; pusta nazwa jest pomijana). Po sukcesie
	/// nowa sublista zostaje wybrana, więc ekran pokazuje jej pustą listę pozycji, a trwająca edycja
	/// pozycji jest przerywana. Przy błędzie serwisu sublisty i wybór się nie zmieniają.
	func createSublist() async {
		let name = newSublistName.trimmingCharacters(in: .whitespacesAndNewlines)

		guard !name.isEmpty else { return }

		do {
			let sublist = try await listsDataService.createSublist(name: name, listID: listID)
			list?.sublists.append(sublist)
			cancelItemEditing()
			selectedSublistID = sublist.id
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
			let item = try await listsDataService.createItem(name: name, listID: listID, sublistID: sublistID)
			newItemName = ""
			if let sublistID {
				guard let index = list?.sublists.firstIndex(where: { $0.id == sublistID }) else { return }

				list?.sublists[index].items.append(item)
			} else {
				list?.items.append(item)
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

	/// Użytkownik dwukrotnie dotknął pozycji: pole na dole ekranu przechodzi w tryb edycji z jej aktualną nazwą.
	func itemDoubleTapped(_ item: ShoppingItem) {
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
				listID: listID,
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
				listID: listID,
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
			try await listsDataService.deleteItem(id: item.id, listID: listID, sublistID: sublistID)
			removeItem(id: item.id, sublistID: sublistID)
			if isEditing(item) {
				cancelItemEditing()
			}
		} catch {
			AppLogger.error("Deleting item failed: \(error)")
		}
	}

	// MARK: - Zmiana kolejności pozycji

	/// Użytkownik przeciągnął pozycje w nowe miejsce: przed pozycję `beforeItemID` albo – gdy jest `nil` –
	/// na koniec. Kolejność wynika z `sortOrder`, więc zmienia się tylko `sortOrder` przenoszonych pozycji.
	/// Nowa kolejność widoczna od razu, żeby upuszczona pozycja nie wracała na chwilę na stare miejsce;
	/// po sukcesie pozycje są podmieniane na zwrócone przez serwis, przy błędzie przywracana jest
	/// poprzednia kolejność.
	func itemsMoved(_ ids: [UUID], before beforeItemID: UUID?) async {
		guard !ids.isEmpty else { return }

		// Miejsce pozycji zapamiętane przed wywołaniem serwisu – wybór sublisty może się zmienić w trakcie.
		let sublistID = selectedSublistID
		let previousItems = items
		let sortOrders = previousItems.sortOrdersAfterMoving(ids, before: beforeItemID)
		let movedItems = previousItems.map { item in
			var item = item
			item.sortOrder = sortOrders[item.id] ?? item.sortOrder
			return item
		}

		// Upuszczenie w tym samym miejscu nie zmienia kolejności – bez wywołania serwisu.
		guard movedItems.sortedForDisplay().map(\.id) != previousItems.map(\.id) else { return }

		setItems(movedItems, sublistID: sublistID)
		do {
			let changedItems = try await listsDataService.moveItems(
				ids: ids,
				beforeItemID: beforeItemID,
				listID: listID,
				sublistID: sublistID
			)
			for item in changedItems {
				replace(item, sublistID: sublistID)
			}
		} catch {
			AppLogger.error("Moving items failed: \(error)")
			setItems(previousItems, sublistID: sublistID)
		}
	}

	// MARK: - Pomocnicze

	/// Ustawia pozycje listy głównej albo wskazanej sublisty.
	private func setItems(_ items: [ShoppingItem], sublistID: UUID?) {
		if let sublistID {
			guard let sublistIndex = list?.sublists.firstIndex(where: { $0.id == sublistID }) else { return }

			list?.sublists[sublistIndex].items = items
		} else {
			list?.items = items
		}
	}

	/// Kończy tryb edycji i czyści pole.
	private func cancelItemEditing() {
		editingItemID = nil
		newItemName = ""
	}

	/// Usuwa pozycję z listy głównej albo ze wskazanej sublisty.
	private func removeItem(id: UUID, sublistID: UUID?) {
		if let sublistID {
			guard let sublistIndex = list?.sublists.firstIndex(where: { $0.id == sublistID }) else { return }

			list?.sublists[sublistIndex].items.removeAll { $0.id == id }
		} else {
			list?.items.removeAll { $0.id == id }
		}
	}

	/// Podmienia pozycję o tym samym identyfikatorze w liście głównej albo we wskazanej subliście.
	private func replace(_ item: ShoppingItem, sublistID: UUID?) {
		if let sublistID {
			guard let sublistIndex = list?.sublists.firstIndex(where: { $0.id == sublistID }),
				let index = list?.sublists[sublistIndex].items.firstIndex(where: { $0.id == item.id })
			else { return }

			list?.sublists[sublistIndex].items[index] = item
		} else {
			guard let index = list?.items.firstIndex(where: { $0.id == item.id }) else { return }

			list?.items[index] = item
		}
	}

}
