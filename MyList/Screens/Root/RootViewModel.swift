import Observation

/// Decyduje, który ekran pokazać po uruchomieniu aplikacji.

@MainActor
@Observable
final class RootViewModel {

	/// Ekran aktualnie pokazywany w oknie.
	enum Route: Equatable {
		case splash
		case lists
	}

	private(set) var route: Route = .splash

	/// Czy pokazać alert o braku konta iCloud.
	var isICloudAlertPresented = false

	private let startupService: any StartupService
	private let minimumSplashDuration: Duration

	init(startupService: any StartupService, minimumSplashDuration: Duration = .seconds(1)) {
		self.startupService = startupService
		self.minimumSplashDuration = minimumSplashDuration
	}

	/// Sprawdza konto iCloud, pokazując ekran startowy co najmniej `minimumSplashDuration`.
	/// Przy dostępnym koncie przechodzi do kolejnego ekranu, w przeciwnym razie pokazuje alert.
	func start() async {
		let clock = ContinuousClock()
		let deadline = clock.now + minimumSplashDuration
		let isICloudAccountAvailable = await checkICloudAccount()

		try? await Task.sleep(until: deadline, clock: clock)

		guard isICloudAccountAvailable else {
			AppLogger.warning("iCloud account unavailable")
			isICloudAlertPresented = true
			return
		}

		AppLogger.success("iCloud account available")
		route = .lists
	}

	/// Użytkownik akceptuje pracę bez synchronizacji iCloud.
	func continueWithoutICloud() {
		AppLogger.info("UI: tapped 'Continue Without Sync'")
		route = .lists
	}

	/// Użytkownik wybiera zalogowanie do iCloud.
	func signInToICloud() {
		AppLogger.info("UI: tapped 'Sign In to iCloud'")
		// TODO(step-3): otworzyć Ustawienia i po powrocie do aplikacji ponownie sprawdzić konto iCloud
	}

	// MARK: - Prywatne

	/// Zwraca status konta iCloud; błąd sprawdzenia traktuje jak brak konta, żeby nie blokować ekranu startowego.
	private func checkICloudAccount() async -> Bool {
		do {
			return try await startupService.isICloudAccountAvailable()
		} catch {
			AppLogger.error("iCloud account check failed: \(error)")
			return false
		}
	}

}
