import Foundation

/// Błędy zgłaszane przez `ListsDataService`.

nonisolated enum ListsDataServiceError: Error {

	/// Nie znaleziono listy o podanym identyfikatorze.
	case listNotFound(id: UUID)

	/// Nie znaleziono sublisty o podanym identyfikatorze.
	case sublistNotFound(id: UUID)

	/// Nie znaleziono pozycji o podanym identyfikatorze.
	case itemNotFound(id: UUID)

	/// Nie udało się zapisać zmian w magazynie danych; zawiera błąd zgłoszony przez Core Data.
	case saveFailed(any Error)

}
