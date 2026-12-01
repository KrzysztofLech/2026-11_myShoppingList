/// Przygotowuje start aplikacji; po zakończeniu `prepare()` można zamknąć ekran startowy.

// MARK: - Protokół

nonisolated protocol StartupService: Sendable {

	/// Kończy się, gdy aplikacja jest gotowa do przejścia dalej.
	/// Rzuca `CancellationError`, gdy zadanie zostanie anulowane.
	func prepare() async throws

}

// MARK: - Implementacja

/// Przygotowanie startu: zapewnia minimalny czas wyświetlania ekranu startowego.
nonisolated struct StartupServiceImp: StartupService {

	/// Domyślny minimalny czas wyświetlania ekranu startowego.
	static let defaultMinimumDuration: Duration = .seconds(1)

	private let minimumDuration: Duration

	init(minimumDuration: Duration = StartupServiceImp.defaultMinimumDuration) {
		self.minimumDuration = minimumDuration
	}

	func prepare() async throws {
		try await Task.sleep(for: minimumDuration)
	}

}
