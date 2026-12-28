import CloudKit

/// Przygotowuje start aplikacji; na podstawie jego wyniku zamykany jest ekran startowy.

// MARK: - Protokół

nonisolated protocol StartupService: Sendable {

	/// Sprawdza, czy użytkownik jest zalogowany do iCloud i może korzystać z synchronizacji.
	/// Rzuca `StartupServiceError`, gdy nie da się pobrać statusu konta.
	func isICloudAccountAvailable() async throws -> Bool

	/// Ładuje magazyn danych z listami. Rzuca `StartupServiceError.dataLoadFailed`, gdy się nie uda.
	func loadData() async throws

	/// Odsuwa magazyn danych, którego nie da się załadować, i zaczyna z nowym, pustym magazynem.
	/// Rzuca `StartupServiceError.dataResetFailed`, gdy się nie uda.
	func resetData() async throws

}

// MARK: - Implementacja

/// Przygotowanie startu: ładuje magazyn danych i sprawdza status konta iCloud przez CloudKit.
nonisolated struct StartupServiceImp: StartupService {

	/// Ładuje magazyn danych; wstrzykiwany, żeby w testach i podglądach dało się wymusić błąd.
	private let loadStores: @Sendable () throws -> Void

	/// Odsuwa magazyn danych i ładuje nowy, pusty; wstrzykiwany jak `loadStores`.
	private let resetStores: @Sendable () throws -> Void

	/// Pobiera status konta iCloud; wstrzykiwany, żeby w testach i podglądach nie odpytywać CloudKit.
	private let accountStatus: @Sendable () async throws -> CKAccountStatus

	/// Start na magazynie danych `persistence`.
	init(
		persistence: PersistenceController,
		accountStatus: @escaping @Sendable () async throws -> CKAccountStatus = StartupServiceImp.containerAccountStatus
	) {
		self.init(
			loadStores: { try persistence.loadStores() },
			resetStores: { try persistence.resetStores() },
			accountStatus: accountStatus
		)
	}

	/// Start z podanymi funkcjami ładowania i odsuwania magazynu – do testów i podglądów.
	init(
		loadStores: @escaping @Sendable () throws -> Void,
		resetStores: @escaping @Sendable () throws -> Void = {},
		accountStatus: @escaping @Sendable () async throws -> CKAccountStatus = StartupServiceImp.containerAccountStatus
	) {
		self.loadStores = loadStores
		self.resetStores = resetStores
		self.accountStatus = accountStatus
	}

	/// `@concurrent`, bo `loadStores` działa synchronicznie i nie może blokować wątku głównego.
	@concurrent
	func loadData() async throws {
		do {
			try loadStores()
		} catch {
			AppLogger.error("Loading data failed: \(error)")
			throw StartupServiceError.dataLoadFailed(error)
		}
	}

	/// `@concurrent` z tego samego powodu co `loadData()`.
	@concurrent
	func resetData() async throws {
		do {
			try resetStores()
		} catch {
			AppLogger.error("Starting over with empty data failed: \(error)")
			throw StartupServiceError.dataResetFailed(error)
		}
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
