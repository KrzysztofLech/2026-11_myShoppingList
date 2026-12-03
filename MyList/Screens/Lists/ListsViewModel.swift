import Foundation
import Observation

/// Stan ekranu list: listy główne i popup dodawania nowej listy.

@MainActor
@Observable
final class ListsViewModel {

	private(set) var lists: [ShoppingList] = []

	/// Czy pokazać popup z polem na nazwę nowej listy.
	var isNewListAlertPresented = false

	/// Nazwa wpisywana w popupie nowej listy.
	var newListName = ""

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

	/// Usuwa listy wskazane gestem przesunięcia. Wiersze znikają od razu, a przy błędzie serwisu
	/// listy są pobierane ponownie, żeby ekran odpowiadał danym.
	func deleteLists(at offsets: IndexSet) async {
		let deletedLists = offsets.map { lists[$0] }
		let deletedIDs = Set(deletedLists.map(\.id))
		lists.removeAll { deletedIDs.contains($0.id) }

		do {
			for list in deletedLists {
				try await listsDataService.deleteList(id: list.id)
			}
		} catch {
			AppLogger.error("Deleting lists failed: \(error)")
			await loadLists()
		}
	}

	// MARK: - Metody związane z dodaniem nowej listy

	/// Użytkownik dotknął „+”: pokazuje pusty popup nowej listy.
	func addListTapped() {
		AppLogger.info("UI: tapped 'Add List'")
		newListName = ""
		isNewListAlertPresented = true
	}

	/// Użytkownik zatwierdził popup nowej listy.
	func createList() {
		AppLogger.info("UI: tapped 'Add' in new list alert")
		// TODO(step-2): utworzyć listę w serwisie danych i dopisać ją na koniec 'lists'
	}

	/// Użytkownik anulował popup nowej listy.
	func cancelNewList() {
		AppLogger.info("UI: tapped 'Cancel' in new list alert")
	}

	/// Użytkownik dotknął listę.
	func selectList(_ list: ShoppingList) {
		AppLogger.info("UI: tapped list '\(list.name)'")
		// TODO(step-2): zalogować wybór listy (nawigacja do detali w kolejnym kroku)
	}

}
