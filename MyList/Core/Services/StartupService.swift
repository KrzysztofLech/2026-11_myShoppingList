import CloudKit

/// Przygotowuje start aplikacji; na podstawie jego wyniku zamykany jest ekran startowy.

// MARK: - Protokół

nonisolated protocol StartupService: Sendable {

	/// Sprawdza, czy użytkownik jest zalogowany do iCloud i może korzystać z synchronizacji.
	/// Rzuca `StartupServiceError`, gdy nie da się pobrać statusu konta.
	func isICloudAccountAvailable() async throws -> Bool

	/// Ładuje magazyn danych z listami, synchronizowany z iCloud, gdy `isCloudSyncEnabled` jest `true`.
	/// Rzuca `StartupServiceError.dataLoadFailed`, gdy się nie uda.
	func loadData(isCloudSyncEnabled: Bool) async throws

	/// Odsuwa magazyn danych, którego nie da się załadować, i zaczyna z nowym, pustym magazynem,
	/// synchronizowanym z iCloud, gdy `isCloudSyncEnabled` jest `true`.
	/// Rzuca `StartupServiceError.dataResetFailed`, gdy się nie uda.
	func resetData(isCloudSyncEnabled: Bool) async throws

	/// Czeka na pierwsze pobranie danych z iCloud po załadowaniu magazynu, ale nie dłużej niż ustalony limit,
	/// żeby bez internetu ekran startowy nie blokował aplikacji. Bez synchronizacji kończy się od razu.
	func waitForInitialSync() async

}

// MARK: - Implementacja

/// Przygotowanie startu: ładuje magazyn danych i sprawdza status konta iCloud przez CloudKit.
nonisolated struct StartupServiceImp: StartupService {

	/// Ładuje magazyn danych (parametr: czy synchronizować z iCloud); wstrzykiwany, żeby w testach i podglądach
	/// dało się wymusić błąd.
	private let loadStores: @Sendable (Bool) throws -> Void

	/// Odsuwa magazyn danych i ładuje nowy, pusty (parametr: czy synchronizować z iCloud); wstrzykiwany jak
	/// `loadStores`.
	private let resetStores: @Sendable (Bool) throws -> Void

	/// Pobiera status konta iCloud; wstrzykiwany, żeby w testach i podglądach nie odpytywać CloudKit.
	private let accountStatus: @Sendable () async throws -> CKAccountStatus

	/// Czeka na pierwsze pobranie z iCloud najwyżej podany czas; zwraca `false` po upływie limitu.
	/// Wstrzykiwany, żeby w testach i podglądach nie czekać na CloudKit.
	private let waitForInitialImport: @Sendable (Duration) async -> Bool

	/// Najdłuższy czas oczekiwania na pierwsze pobranie z iCloud na ekranie startowym.
	static let initialSyncTimeout: Duration = .seconds(3)

	/// Start na magazynie danych `persistence`.
	init(
		persistence: PersistenceController,
		accountStatus: @escaping @Sendable () async throws -> CKAccountStatus = StartupServiceImp.containerAccountStatus
	) {
		self.init(
			loadStores: { try persistence.loadStores(isCloudSyncEnabled: $0) },
			resetStores: { try persistence.resetStores(isCloudSyncEnabled: $0) },
			accountStatus: accountStatus,
			waitForInitialImport: { await persistence.waitForInitialImport(timeout: $0) }
		)
	}

	/// Start z podanymi funkcjami ładowania i odsuwania magazynu – do testów i podglądów.
	init(
		loadStores: @escaping @Sendable (Bool) throws -> Void,
		resetStores: @escaping @Sendable (Bool) throws -> Void = { _ in },
		accountStatus: @escaping @Sendable () async throws -> CKAccountStatus =
			StartupServiceImp.containerAccountStatus,
		waitForInitialImport: @escaping @Sendable (Duration) async -> Bool = { _ in true }
	) {
		self.loadStores = loadStores
		self.resetStores = resetStores
		self.accountStatus = accountStatus
		self.waitForInitialImport = waitForInitialImport
	}

	/// `@concurrent`, bo `loadStores` działa synchronicznie i nie może blokować wątku głównego.
	@concurrent
	func loadData(isCloudSyncEnabled: Bool) async throws {
		do {
			try loadStores(isCloudSyncEnabled)
		} catch {
			AppLogger.error("Loading data failed: \(error)")
			throw StartupServiceError.dataLoadFailed(error)
		}
	}

	/// `@concurrent` z tego samego powodu co `loadData(isCloudSyncEnabled:)`.
	@concurrent
	func resetData(isCloudSyncEnabled: Bool) async throws {
		do {
			try resetStores(isCloudSyncEnabled)
		} catch {
			AppLogger.error("Starting over with empty data failed: \(error)")
			throw StartupServiceError.dataResetFailed(error)
		}
	}

	func waitForInitialSync() async {
		if await waitForInitialImport(Self.initialSyncTimeout) {
			AppLogger.success("Initial iCloud sync finished")
		} else {
			AppLogger.warning("Initial iCloud sync not finished within \(Self.initialSyncTimeout), showing local data")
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

	/// Status konta iCloud z kontenera CloudKit aplikacji.
	private static func containerAccountStatus() async throws -> CKAccountStatus {
		try await CKContainer(identifier: CloudKitConfiguration.containerIdentifier).accountStatus()
	}

}
