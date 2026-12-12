import Foundation
import Observation

/// Stan ekranu list: listy główne, popup dodawania nowej listy i potwierdzenie usunięcia listy.

@MainActor
@Observable
final class ListsViewModel {

	private(set) var lists: [ShoppingList] = []

	/// Czy pokazać popup z polem na nazwę nowej listy.
	var isNewListAlertPresented = false

	/// Nazwa wpisywana w popupie nowej listy.
	var newListName = ""

	/// Czy pokazać alert z potwierdzeniem usunięcia listy.
	var isDeleteListAlertPresented = false

	/// Lista czekająca na potwierdzenie usunięcia.
	private(set) var listPendingDeletion: ShoppingList?

	private let listsDataService: any ListsDataService

	init(listsDataService: any ListsDataService) {
		self.listsDataService = listsDataService
	}

	// MARK: - Pobieranie list

	/// Pobiera listy główne z serwisu; przy błędzie zostawia dotychczasowe listy.
	func loadLists() async {
		do {
			lists = try await listsDataService.mainLists()
		} catch {
			AppLogger.error("Loading lists failed: \(error)")
		}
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

	// MARK: - Detale listy

	/// Tworzy ViewModel ekranu detali dla wybranej listy; dane listy są przekazywane bezpośrednio.
	func makeListDetailViewModel(for list: ShoppingList) -> ListDetailViewModel {
		ListDetailViewModel(list: list, listsDataService: listsDataService)
	}

}
