import Testing

@testable import MyList

@MainActor
struct RootViewModelTests {

	/// Zaślepka serwisu startu z kontrolowanym statusem konta iCloud lub błędem jego sprawdzenia
	/// oraz z opcjonalnymi błędami ładowania danych i rozpoczynania od nowa.
	private struct StartupServiceStub: StartupService {

		var error: (any Error)?
		var iCloudAccountAvailable = true
		var dataLoadError: (any Error)?
		var dataResetError: (any Error)?

		func isICloudAccountAvailable() async throws -> Bool {
			if let error {
				throw error
			}
			return iCloudAccountAvailable
		}

		func loadData(isCloudSyncEnabled: Bool) async throws {
			if let dataLoadError {
				throw dataLoadError
			}
		}

		func resetData(isCloudSyncEnabled: Bool) async throws {
			if let dataResetError {
				throw dataResetError
			}
		}

		func waitForInitialSync() async {}

	}

	/// Zaślepka serwisu startu, której status konta iCloud można zmienić w trakcie testu; zapamiętuje,
	/// czy dane ładowano i odsuwano z synchronizacją iCloud.
	private actor ChangingStartupServiceStub: StartupService {

		private var iCloudAccountAvailable: Bool
		private var accountCheckError: (any Error)?
		private var dataLoadError: (any Error)?

		/// Decyzje o synchronizacji przy kolejnych ładowaniach danych.
		private(set) var loadSyncDecisions: [Bool] = []

		/// Decyzje o synchronizacji przy kolejnych rozpoczęciach od nowa.
		private(set) var resetSyncDecisions: [Bool] = []

		/// Liczba oczekiwań na pierwsze pobranie z iCloud.
		private(set) var initialSyncWaitCount = 0

		init(
			iCloudAccountAvailable: Bool,
			accountCheckError: (any Error)? = nil,
			dataLoadError: (any Error)? = nil
		) {
			self.iCloudAccountAvailable = iCloudAccountAvailable
			self.accountCheckError = accountCheckError
			self.dataLoadError = dataLoadError
		}

		func setICloudAccountAvailable(_ isAvailable: Bool) {
			iCloudAccountAvailable = isAvailable
		}

		func setDataLoadError(_ error: (any Error)?) {
			dataLoadError = error
		}

		func isICloudAccountAvailable() async throws -> Bool {
			if let accountCheckError {
				throw accountCheckError
			}
			return iCloudAccountAvailable
		}

		func loadData(isCloudSyncEnabled: Bool) async throws {
			loadSyncDecisions.append(isCloudSyncEnabled)
			if let dataLoadError {
				throw dataLoadError
			}
		}

		func resetData(isCloudSyncEnabled: Bool) async throws {
			resetSyncDecisions.append(isCloudSyncEnabled)
		}

		func waitForInitialSync() async {
			initialSyncWaitCount += 1
		}

	}

	/// Tworzy ViewModel bez minimalnego czasu ekranu startowego, żeby testy nie czekały.
	/// Bez `listsDataService` – serwis z przykładowymi listami na nowym magazynie w pamięci.
	private func makeViewModel(
		_ startupService: any StartupService = StartupServiceStub(),
		listsDataService: (any ListsDataService)? = nil,
		minimumSplashDuration: Duration = .zero
	) throws -> RootViewModel {
		RootViewModel(
			startupService: startupService,
			listsDataService: try listsDataService ?? makeListsDataService(),
			minimumSplashDuration: minimumSplashDuration
		)
	}

	@Test func initialRouteIsSplash() throws {
		let viewModel = try makeViewModel()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func startSwitchesToListsWhenICloudAccountIsAvailable() async throws {
		let viewModel = try makeViewModel()

		await viewModel.start()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func startShowsAlertWhenICloudAccountIsUnavailable() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func failedICloudAccountCheckShowsAlert() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(error: CancellationError()))

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func startKeepsSplashForAtLeastMinimumDuration() async throws {
		let minimumSplashDuration: Duration = .milliseconds(50)
		let viewModel = try makeViewModel(minimumSplashDuration: minimumSplashDuration)
		let clock = ContinuousClock()

		let elapsed = await clock.measure {
			await viewModel.start()
		}

		#expect(elapsed >= minimumSplashDuration)
		#expect(viewModel.route == .lists)
	}

	@Test func continueWithoutICloudSwitchesToLists() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()

		viewModel.continueWithoutICloud()

		#expect(viewModel.route == .lists)
	}

	@Test func signInToICloudKeepsSplash() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()

		viewModel.signInToICloud()

		#expect(viewModel.route == .splash)
	}

	@Test func returningFromSettingsSignedInSwitchesToLists() async throws {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: false)
		let viewModel = try makeViewModel(startupService)
		await viewModel.start()
		viewModel.signInToICloud()
		viewModel.isICloudAlertPresented = false

		await startupService.setICloudAccountAvailable(true)
		await viewModel.appDidBecomeActive()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func returningFromSettingsStillSignedOutShowsAlertAgain() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()
		viewModel.signInToICloud()
		viewModel.isICloudAlertPresented = false

		await viewModel.appDidBecomeActive()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func becomingActiveWithoutSignInDoesNotRecheckAccount() async throws {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: false)
		let viewModel = try makeViewModel(startupService)
		await viewModel.start()

		await startupService.setICloudAccountAvailable(true)
		await viewModel.appDidBecomeActive()

		#expect(viewModel.route == .splash)
	}

	@Test func listsViewModelLoadsListsFromInjectedService() async throws {
		let lists = Array(ShoppingList.samples.prefix(1))
		let viewModel = try makeViewModel(listsDataService: makeListsDataService(lists: lists))
		let listsViewModel = viewModel.makeListsViewModel()

		await listsViewModel.loadLists()

		#expect(listsViewModel.lists == lists)
	}

	// MARK: - Ładowanie danych

	@Test func loadedDataAndAvailableICloudSwitchToLists() async throws {
		let viewModel = try makeViewModel()

		await viewModel.start()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isDataLoadAlertPresented == false)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func loadedDataWithoutICloudShowsOnlyICloudAlert() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
		#expect(viewModel.isDataLoadAlertPresented == false)
	}

	@Test func failedDataLoadShowsDataAlertAndKeepsSplash() async throws {
		let viewModel = try makeViewModel(
			StartupServiceStub(iCloudAccountAvailable: false, dataLoadError: CancellationError())
		)

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isDataLoadAlertPresented)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func retryAfterFixedDataLoadSwitchesToLists() async throws {
		let startupService = ChangingStartupServiceStub(
			iCloudAccountAvailable: true,
			dataLoadError: CancellationError()
		)
		let viewModel = try makeViewModel(startupService)
		await viewModel.start()

		await startupService.setDataLoadError(nil)
		await viewModel.retryDataLoad()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isDataLoadAlertPresented == false)
	}

	@Test func retryWithStillFailingDataLoadShowsDataAlertAgain() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(dataLoadError: CancellationError()))
		await viewModel.start()

		await viewModel.retryDataLoad()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isDataLoadAlertPresented)
	}

	// MARK: - Synchronizacja iCloud

	@Test func availableICloudAccountLoadsDataWithSync() async throws {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: true)
		let viewModel = try makeViewModel(startupService)

		await viewModel.start()

		#expect(await startupService.loadSyncDecisions == [true])
	}

	@Test func unavailableICloudAccountLoadsDataWithoutSync() async throws {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: false)
		let viewModel = try makeViewModel(startupService)

		await viewModel.start()

		#expect(await startupService.loadSyncDecisions == [false])
	}

	@Test func failedICloudAccountCheckLoadsDataWithoutSync() async throws {
		let startupService = ChangingStartupServiceStub(
			iCloudAccountAvailable: true,
			accountCheckError: CancellationError()
		)
		let viewModel = try makeViewModel(startupService)

		await viewModel.start()

		#expect(await startupService.loadSyncDecisions == [false])
	}

	@Test func confirmedStartOverResetsDataWithSyncDecidedByAccount() async throws {
		let startupService = ChangingStartupServiceStub(
			iCloudAccountAvailable: false,
			dataLoadError: CancellationError()
		)
		let viewModel = try makeViewModel(startupService)
		await viewModel.start()
		viewModel.startOverTapped()

		await startupService.setICloudAccountAvailable(true)
		await viewModel.confirmStartOver()

		#expect(await startupService.resetSyncDecisions == [true])
	}

	// MARK: - Oczekiwanie na pierwsze pobranie z iCloud

	@Test func availableICloudAccountWaitsForInitialSync() async throws {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: true)
		let viewModel = try makeViewModel(startupService)

		await viewModel.start()

		#expect(await startupService.initialSyncWaitCount == 1)
		#expect(viewModel.route == .lists)
	}

	@Test func unavailableICloudAccountDoesNotWaitForInitialSync() async throws {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: false)
		let viewModel = try makeViewModel(startupService)

		await viewModel.start()

		#expect(await startupService.initialSyncWaitCount == 0)
	}

	@Test func failedDataLoadDoesNotWaitForInitialSync() async throws {
		let startupService = ChangingStartupServiceStub(
			iCloudAccountAvailable: true,
			dataLoadError: CancellationError()
		)
		let viewModel = try makeViewModel(startupService)

		await viewModel.start()

		#expect(await startupService.initialSyncWaitCount == 0)
	}

	@Test func confirmedStartOverWithICloudWaitsForInitialSync() async throws {
		let startupService = ChangingStartupServiceStub(
			iCloudAccountAvailable: true,
			dataLoadError: CancellationError()
		)
		let viewModel = try makeViewModel(startupService)
		await viewModel.start()
		viewModel.startOverTapped()

		await viewModel.confirmStartOver()

		#expect(await startupService.initialSyncWaitCount == 1)
		#expect(viewModel.route == .lists)
	}

	// MARK: - Zaczynanie od nowa

	@Test func startOverTappedShowsConfirmationInsteadOfDataAlert() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(dataLoadError: CancellationError()))
		await viewModel.start()

		viewModel.startOverTapped()

		#expect(viewModel.isResetDataAlertPresented)
		#expect(viewModel.isDataLoadAlertPresented == false)
	}

	@Test func cancellingStartOverShowsDataAlertAgain() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(dataLoadError: CancellationError()))
		await viewModel.start()
		viewModel.startOverTapped()

		viewModel.cancelStartOver()

		#expect(viewModel.isDataLoadAlertPresented)
		#expect(viewModel.isResetDataAlertPresented == false)
		#expect(viewModel.route == .splash)
	}

	@Test func confirmedStartOverSwitchesToLists() async throws {
		let viewModel = try makeViewModel(StartupServiceStub(dataLoadError: CancellationError()))
		await viewModel.start()
		viewModel.startOverTapped()

		await viewModel.confirmStartOver()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isResetDataAlertPresented == false)
		#expect(viewModel.isDataLoadAlertPresented == false)
	}

	@Test func confirmedStartOverWithoutICloudShowsICloudAlert() async throws {
		let viewModel = try makeViewModel(
			StartupServiceStub(iCloudAccountAvailable: false, dataLoadError: CancellationError())
		)
		await viewModel.start()
		viewModel.startOverTapped()

		await viewModel.confirmStartOver()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func failedStartOverShowsDataAlertAgain() async throws {
		let viewModel = try makeViewModel(
			StartupServiceStub(dataLoadError: CancellationError(), dataResetError: CancellationError())
		)
		await viewModel.start()
		viewModel.startOverTapped()

		await viewModel.confirmStartOver()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isDataLoadAlertPresented)
	}

}
