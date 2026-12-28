import Foundation

/// Błędy zgłaszane przez `PersistenceController`.

nonisolated enum PersistenceError: Error {

	/// Nie udało się załadować magazynu danych; zawiera błąd zgłoszony przez Core Data.
	case storeLoadFailed(any Error)

	/// Nie udało się zapisać zmian w magazynie; zawiera błąd zgłoszony przez Core Data.
	case saveFailed(any Error)

	/// Nie udało się odsunąć pliku magazynu przed rozpoczęciem od nowa; zawiera błąd systemu plików.
	case storeResetFailed(any Error)

}
