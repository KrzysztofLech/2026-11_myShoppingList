import Foundation
import Observation

/// Stan ekranu list: listy główne, popupy dodawania i zmiany nazwy listy oraz potwierdzenie usunięcia listy.

@MainActor
@Observable
final class ListsViewModel {

	private(set) var lists: [ShoppingList] = []

	/// Czy listy można przeciągać – dopiero przy co najmniej dwóch jest co przestawiać.
	var canReorderLists: Bool {
		lists.count > 1
	}

	/// Czy trwa pobieranie list z serwisu.
	private(set) var isLoading = false

	/// Czy pokazać popup z polem na nazwę nowej listy.
	var isNewListAlertPresented = false

	/// Nazwa wpisywana w popupie nowej listy.
	var newListName = ""

	/// Czy pokazać alert z potwierdzeniem usunięcia listy.
	var isDeleteListAlertPresented = false

	/// Lista czekająca na potwierdzenie usunięcia.
	private(set) var listPendingDeletion: ShoppingList?

	/// Czy pokazać popup z polem na nową nazwę listy.
	var isRenameListAlertPresented = false

	/// Nazwa edytowana w popupie zmiany nazwy listy.
	var renamedListName = ""

	/// Lista, której nazwa jest zmieniana.
	private(set) var listPendingRename: ShoppingList?

	/// Ścieżka nawigacji ekranu: identyfikatory list, których detale są otwarte.
	var navigationPath: [ShoppingList.ID] = []

	private let listsDataService: any ListsDataService

	init(listsDataService: any ListsDataService) {
		self.listsDataService = listsDataService
	}

	// MARK: - Pobieranie list

	/// Pobiera listy główne z serwisu; przy błędzie zostawia dotychczasowe listy.
	func loadLists() async {
		isLoading = true
		defer { isLoading = false }

		do {
			lists = try await listsDataService.mainLists()
		} catch {
			AppLogger.error("Loading lists failed: \(error)")
		}
	}

	/// Nasłuchuje zmian danych spoza aplikacji (np. z iCloud) i po każdej ponownie pobiera listy.
	/// Działa do anulowania zadania, w którym zostało wywołane.
	func observeRemoteChanges() async {
		for await _ in listsDataService.remoteChanges() {
			await loadLists()
		}
	}

	// MARK: - Zmiana nazwy listy

	/// Użytkownik wybrał 'Zmień nazwę' w wierszu listy: zapamiętuje listę i pokazuje popup z jej aktualną nazwą.
	func renameListTapped(_ list: ShoppingList) {
		listPendingRename = list
		renamedListName = list.name
		isRenameListAlertPresented = true
	}

	/// Użytkownik zatwierdził popup zmiany nazwy. Nazwa bez spacji na brzegach; pusta lub niezmieniona
	/// nazwa jest pomijana. Przy błędzie serwisu nazwa się nie zmienia.
	func renameList() async {
		let name = renamedListName.trimmingCharacters(in: .whitespacesAndNewlines)

		guard let list = listPendingRename else { return }

		listPendingRename = nil

		guard !name.isEmpty, name != list.name else { return }

		do {
			try await listsDataService.renameList(id: list.id, name: name)
			guard let index = lists.firstIndex(where: { $0.id == list.id }) else { return }

			lists[index].name = name
		} catch {
			AppLogger.error("Renaming list failed: \(error)")
		}
	}

	/// Użytkownik anulował zmianę nazwy listy.
	func cancelRenameList() {
		listPendingRename = nil
	}

	// MARK: - Usuwanie listy

	/// Użytkownik wybrał 'Usuń' w wierszu listy: zapamiętuje listę i pokazuje alert z potwierdzeniem.
	func deleteListTapped(_ list: ShoppingList) {
		listPendingDeletion = list
		isDeleteListAlertPresented = true
	}

	/// Użytkownik potwierdził usunięcie. Wiersz znika od razu, a przy błędzie serwisu
	/// listy są pobierane ponownie, żeby ekran odpowiadał danym.
	func confirmDeleteList() async {
		guard let list = listPendingDeletion else { return }

		listPendingDeletion = nil
		lists.removeAll { $0.id == list.id }

		do {
			try await listsDataService.deleteList(id: list.id)
		} catch {
			AppLogger.error("Deleting list failed: \(error)")
			await loadLists()
		}
	}

	/// Użytkownik anulował usunięcie listy.
	func cancelDeleteList() {
		listPendingDeletion = nil
	}

	// MARK: - Dodawanie listy

	/// Użytkownik dotknął „+”: pokazuje pusty popup nowej listy.
	func addListTapped() {
		newListName = ""
		isNewListAlertPresented = true
	}

	/// Użytkownik zatwierdził popup nowej listy. Nazwa bez spacji na brzegach;
	/// pusta nazwa jest pomijana. Przy błędzie serwisu listy nie zmieniają się.
	func createList() async {
		let name = newListName.trimmingCharacters(in: .whitespacesAndNewlines)

		guard !name.isEmpty else { return }

		do {
			let list = try await listsDataService.createList(name: name)
			lists.append(list)
		} catch {
			AppLogger.error("Creating list failed: \(error)")
		}
	}

	/// Użytkownik anulował popup nowej listy.
	func cancelNewList() {
		AppLogger.info("UI: tapped 'Cancel' in new list alert")
	}

	// MARK: - Zmiana kolejności list

	/// Użytkownik przeciągnął listy w nowe miejsce: przed listę `beforeListID` albo – gdy jest `nil` – na koniec.
	/// Kolejność wynika z `sortOrder`, więc zmienia się tylko `sortOrder` przenoszonych list. Nowa kolejność
	/// widoczna od razu, żeby upuszczona lista nie wracała na chwilę na stare miejsce; po sukcesie listy są
	/// podmieniane na zwrócone przez serwis, przy błędzie przywracana jest poprzednia kolejność.
	func listsMoved(_ ids: [UUID], before beforeListID: UUID?) async {
		guard !ids.isEmpty else { return }

		let previousLists = lists
		let sortOrders = previousLists.sortOrdersAfterMoving(ids, before: beforeListID)
		let movedLists = previousLists
			.map { list in
				var list = list
				list.sortOrder = sortOrders[list.id] ?? list.sortOrder
				return list
			}
			.sortedForDisplay()

		// Upuszczenie w tym samym miejscu nie zmienia kolejności – bez wywołania serwisu.
		guard movedLists.map(\.id) != previousLists.map(\.id) else { return }

		lists = movedLists
		do {
			let changedLists = try await listsDataService.moveLists(ids: ids, beforeListID: beforeListID)
			for list in changedLists {
				guard let index = lists.firstIndex(where: { $0.id == list.id }) else { continue }

				lists[index] = list
			}
		} catch {
			AppLogger.error("Moving lists failed: \(error)")
			lists = previousLists
		}
	}

	// MARK: - Detale listy

	/// Użytkownik wybrał 'Otwórz' w menu kontekstowym wiersza listy: przechodzi do detali tej listy.
	func openListTapped(_ list: ShoppingList) {
		navigationPath.append(list.id)
	}

	/// Tworzy ViewModel ekranu detali dla wybranej listy; przekazywany jest tylko jej identyfikator,
	/// a dane listy ekran detali pobiera sam z serwisu.
	func makeListDetailViewModel(listID: UUID) -> ListDetailViewModel {
		ListDetailViewModel(listID: listID, listsDataService: listsDataService)
	}

}
