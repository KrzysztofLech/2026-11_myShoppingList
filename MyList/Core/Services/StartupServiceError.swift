/// Błędy zgłaszane przez `StartupService`.

nonisolated enum StartupServiceError: Error {

	/// Nie udało się pobrać statusu konta iCloud; `underlying` zawiera szczegóły techniczne.
	case accountStatusCheckFailed(underlying: any Error)

	/// Nie udało się załadować magazynu danych; zawiera błąd `PersistenceError`.
	case dataLoadFailed(any Error)

	/// Nie udało się zacząć od nowa z pustym magazynem danych; zawiera błąd `PersistenceError`.
	case dataResetFailed(any Error)

}
