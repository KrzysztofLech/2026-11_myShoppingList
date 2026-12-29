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

	/// Czy pokazać alert o błędzie ładowania danych.
	var isDataLoadAlertPresented = false

	/// Czy pokazać pytanie o potwierdzenie rozpoczęcia od nowa (z pustym magazynem danych).
	var isResetDataAlertPresented = false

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

	/// Sprawdza konto iCloud, a potem ładuje dane, pokazując ekran startowy co najmniej `minimumSplashDuration`.
	/// Dane są synchronizowane z iCloud tylko przy dostępnym koncie; opcje synchronizacji trzeba ustawić przed
	/// załadowaniem magazynu, dlatego konto jest sprawdzane najpierw, a zalogowanie w trakcie sesji włącza
	/// synchronizację dopiero przy następnym uruchomieniu.
	/// Przy błędzie ładowania danych pokazuje alert danych i zostaje na ekranie startowym (alert iCloud nie ma
	/// wtedy sensu). Gdy dane są załadowane: przy dostępnym koncie przechodzi do list, w przeciwnym razie
	/// pokazuje alert iCloud.
	func start() async {
		let clock = ContinuousClock()
		let deadline = clock.now + minimumSplashDuration
		let iCloudAccountAvailable = await checkICloudAccount()
		let dataLoaded = await loadData(isCloudSyncEnabled: iCloudAccountAvailable)

		// Przy synchronizacji ekran startowy czeka (z limitem) na dane z iCloud, żeby lista nie mignęła pusta.
		if dataLoaded, iCloudAccountAvailable {
			await startupService.waitForInitialSync()
		}

		try? await Task.sleep(until: deadline, clock: clock)

		guard dataLoaded else {
			isDataLoadAlertPresented = true
			return
		}

		showNextScreen(isICloudAccountAvailable: iCloudAccountAvailable)
	}

	// MARK: - Błąd ładowania danych

	/// Użytkownik ponawia próbę załadowania danych z alertu błędu.
	func retryDataLoad() async {
		isDataLoadAlertPresented = false
		await start()
	}

	/// Użytkownik wybiera w alercie błędu rozpoczęcie od nowa; pokazuje pytanie o potwierdzenie.
	func startOverTapped() {
		isDataLoadAlertPresented = false
		isResetDataAlertPresented = true
	}

	/// Użytkownik rezygnuje z rozpoczęcia od nowa; wraca alert błędu ładowania danych.
	func cancelStartOver() {
		isResetDataAlertPresented = false
		isDataLoadAlertPresented = true
	}

	/// Użytkownik potwierdza rozpoczęcie od nowa: magazyn zostaje odsunięty, a aplikacja startuje z pustym,
	/// synchronizowanym z iCloud przy dostępnym koncie. Przy błędzie wraca alert błędu ładowania danych.
	func confirmStartOver() async {
		isResetDataAlertPresented = false
		let iCloudAccountAvailable = await checkICloudAccount()

		do {
			try await startupService.resetData(isCloudSyncEnabled: iCloudAccountAvailable)
		} catch {
			AppLogger.error("Starting over failed: \(error)")
			isDataLoadAlertPresented = true
			return
		}

		if iCloudAccountAvailable {
			await startupService.waitForInitialSync()
		}
		showNextScreen(isICloudAccountAvailable: iCloudAccountAvailable)
	}

	// MARK: - iCloud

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
		guard isWaitingForICloudSignIn else { return }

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

	/// Ładuje dane, z synchronizacją iCloud albo bez; zwraca `false` przy błędzie.
	private func loadData(isCloudSyncEnabled: Bool) async -> Bool {
		do {
			try await startupService.loadData(isCloudSyncEnabled: isCloudSyncEnabled)
			AppLogger.success("Data loaded")
			return true
		} catch {
			AppLogger.error("Data load failed: \(error)")
			return false
		}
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
