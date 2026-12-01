import CloudKit

/// Przygotowuje start aplikacji; na podstawie jego wyniku zamykany jest ekran startowy.

// MARK: - Protokół

nonisolated protocol StartupService: Sendable {

	/// Sprawdza, czy użytkownik jest zalogowany do iCloud i może korzystać z synchronizacji.
	/// Rzuca `StartupServiceError`, gdy nie da się pobrać statusu konta.
	func isICloudAccountAvailable() async throws -> Bool

}

// MARK: - Implementacja

/// Przygotowanie startu: sprawdza status konta iCloud przez CloudKit.
nonisolated struct StartupServiceImp: StartupService {

	/// Pobiera status konta iCloud; wstrzykiwany, żeby w testach i podglądach nie odpytywać CloudKit.
	private let accountStatus: @Sendable () async throws -> CKAccountStatus

	init(accountStatus: @escaping @Sendable () async throws -> CKAccountStatus = StartupServiceImp.containerAccountStatus) {
		self.accountStatus = accountStatus
	}

	func isICloudAccountAvailable() async throws -> Bool {
		let status: CKAccountStatus
		do {
			status = try await accountStatus()
		} catch {
			throw StartupServiceError.accountStatusCheckFailed(underlying: error)
		}

		// Brak konta, iCloud wyłączony dla aplikacji, konto ograniczone lub chwilowo niegotowe oznaczają,
		// że synchronizacja nie zadziała.
		switch status {
		case .available:
			return true
		case .noAccount, .restricted, .couldNotDetermine, .temporarilyUnavailable:
			return false
		@unknown default:
			return false
		}
	}

	/// Status konta iCloud z domyślnego kontenera CloudKit aplikacji.
	private static func containerAccountStatus() async throws -> CKAccountStatus {
		try await CKContainer.default().accountStatus()
	}

}
