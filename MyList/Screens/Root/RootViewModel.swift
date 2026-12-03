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
	private let listsDataService: any ListsDataService
	private let minimumSplashDuration: Duration

	/// Czy użytkownik przeszedł do Ustawień, żeby zalogować się do iCloud.
	private var isWaitingForICloudSignIn = false

	init(
		startupService: any StartupService,
		listsDataService: any ListsDataService,
		minimumSplashDuration: Duration = .seconds(1)
	) {
		self.startupService = startupService
		self.listsDataService = listsDataService
		self.minimumSplashDuration = minimumSplashDuration
	}

	/// Sprawdza konto iCloud, pokazując ekran startowy co najmniej `minimumSplashDuration`.
	/// Przy dostępnym koncie przechodzi do kolejnego ekranu, w przeciwnym razie pokazuje alert.
	func start() async {
		let clock = ContinuousClock()
		let deadline = clock.now + minimumSplashDuration
		let isICloudAccountAvailable = await checkICloudAccount()

		try? await Task.sleep(until: deadline, clock: clock)

		showNextScreen(isICloudAccountAvailable: isICloudAccountAvailable)
	}

	/// Użytkownik akceptuje pracę bez synchronizacji iCloud.
	func continueWithoutICloud() {
		AppLogger.info("UI: tapped 'Continue Without Sync'")
		route = .lists
	}

	/// Użytkownik wybiera zalogowanie do iCloud; widok otwiera Ustawienia.
	func signInToICloud() {
		AppLogger.info("Opening Settings to sign in to iCloud")
		isWaitingForICloudSignIn = true
	}

	/// Po powrocie z Ustawień ponownie sprawdza konto iCloud; w innych przypadkach nic nie robi.
	func appDidBecomeActive() async {
		guard isWaitingForICloudSignIn else {
			return
		}

		isWaitingForICloudSignIn = false
		showNextScreen(isICloudAccountAvailable: await checkICloudAccount())
	}

	/// Tworzy ViewModel ekranu list z serwisem danych list.
	func makeListsViewModel() -> ListsViewModel {
		ListsViewModel(listsDataService: listsDataService)
	}

	// MARK: - Prywatne

	/// Przy dostępnym koncie przechodzi do ekranu list, w przeciwnym razie pokazuje alert.
	private func showNextScreen(isICloudAccountAvailable: Bool) {
		guard isICloudAccountAvailable else {
			AppLogger.warning("iCloud account unavailable")
			isICloudAlertPresented = true
			return
		}

		AppLogger.success("iCloud account available")
		route = .lists
	}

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
