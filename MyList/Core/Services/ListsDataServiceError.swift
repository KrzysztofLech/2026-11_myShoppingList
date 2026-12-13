import Foundation

/// Błędy zgłaszane przez `ListsDataService`.

nonisolated enum ListsDataServiceError: Error {

	/// Nie znaleziono listy o podanym identyfikatorze.
	case listNotFound(id: UUID)

	/// Nie znaleziono sublisty o podanym identyfikatorze.
	case sublistNotFound(id: UUID)

}
