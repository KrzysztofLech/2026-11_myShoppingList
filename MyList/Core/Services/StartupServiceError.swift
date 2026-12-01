/// Błędy zgłaszane przez `StartupService`.

nonisolated enum StartupServiceError: Error {

	/// Nie udało się pobrać statusu konta iCloud; `underlying` zawiera szczegóły techniczne.
	case accountStatusCheckFailed(underlying: any Error)

}
