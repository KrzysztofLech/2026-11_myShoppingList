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

		func loadData() async throws {
			if let dataLoadError {
				throw dataLoadError
			}
		}

		func resetData() async throws {
			if let dataResetError {
				throw dataResetError
			}
		}

	}

	/// Zaślepka serwisu startu, której status konta iCloud można zmienić w trakcie testu.
	private actor ChangingStartupServiceStub: StartupService {

		private var iCloudAccountAvailable: Bool
		private var dataLoadError: (any Error)?

		init(iCloudAccountAvailable: Bool, dataLoadError: (any Error)? = nil) {
			self.iCloudAccountAvailable = iCloudAccountAvailable
			self.dataLoadError = dataLoadError
		}

		func setICloudAccountAvailable(_ isAvailable: Bool) {
			iCloudAccountAvailable = isAvailable
		}

		func setDataLoadError(_ error: (any Error)?) {
			dataLoadError = error
		}

		func isICloudAccountAvailable() async throws -> Bool {
			iCloudAccountAvailable
		}

		func loadData() async throws {
			if let dataLoadError {
				throw dataLoadError
			}
		}

		func resetData() async throws {}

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
