import Testing

@testable import MyList

@MainActor
struct RootViewModelTests {

	/// Zaślepka serwisu startu z kontrolowanym statusem konta iCloud lub błędem jego sprawdzenia.
	private struct StartupServiceStub: StartupService {

		var error: (any Error)?
		var iCloudAccountAvailable = true

		func isICloudAccountAvailable() async throws -> Bool {
			if let error {
				throw error
			}
			return iCloudAccountAvailable
		}

	}

	/// Zaślepka serwisu startu, której status konta iCloud można zmienić w trakcie testu.
	private actor ChangingStartupServiceStub: StartupService {

		private var iCloudAccountAvailable: Bool

		init(iCloudAccountAvailable: Bool) {
			self.iCloudAccountAvailable = iCloudAccountAvailable
		}

		func setICloudAccountAvailable(_ isAvailable: Bool) {
			iCloudAccountAvailable = isAvailable
		}

		func isICloudAccountAvailable() async throws -> Bool {
			iCloudAccountAvailable
		}

	}

	/// Tworzy ViewModel bez minimalnego czasu ekranu startowego, żeby testy nie czekały.
	private func makeViewModel(
		_ startupService: any StartupService = StartupServiceStub(),
		listsDataService: any ListsDataService = ListsDataServiceImp(),
		minimumSplashDuration: Duration = .zero
	) -> RootViewModel {
		RootViewModel(
			startupService: startupService,
			listsDataService: listsDataService,
			minimumSplashDuration: minimumSplashDuration
		)
	}

	@Test func initialRouteIsSplash() {
		let viewModel = makeViewModel()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func startSwitchesToListsWhenICloudAccountIsAvailable() async {
		let viewModel = makeViewModel()

		await viewModel.start()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func startShowsAlertWhenICloudAccountIsUnavailable() async {
		let viewModel = makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func failedICloudAccountCheckShowsAlert() async {
		let viewModel = makeViewModel(StartupServiceStub(error: CancellationError()))

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func startKeepsSplashForAtLeastMinimumDuration() async {
		let minimumSplashDuration: Duration = .milliseconds(50)
		let viewModel = makeViewModel(minimumSplashDuration: minimumSplashDuration)
		let clock = ContinuousClock()

		let elapsed = await clock.measure {
			await viewModel.start()
		}

		#expect(elapsed >= minimumSplashDuration)
		#expect(viewModel.route == .lists)
	}

	@Test func continueWithoutICloudSwitchesToLists() async {
		let viewModel = makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()

		viewModel.continueWithoutICloud()

		#expect(viewModel.route == .lists)
	}

	@Test func signInToICloudKeepsSplash() async {
		let viewModel = makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()

		viewModel.signInToICloud()

		#expect(viewModel.route == .splash)
	}

	@Test func returningFromSettingsSignedInSwitchesToLists() async {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: false)
		let viewModel = makeViewModel(startupService)
		await viewModel.start()
		viewModel.signInToICloud()
		viewModel.isICloudAlertPresented = false

		await startupService.setICloudAccountAvailable(true)
		await viewModel.appDidBecomeActive()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func returningFromSettingsStillSignedOutShowsAlertAgain() async {
		let viewModel = makeViewModel(StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()
		viewModel.signInToICloud()
		viewModel.isICloudAlertPresented = false

		await viewModel.appDidBecomeActive()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func becomingActiveWithoutSignInDoesNotRecheckAccount() async {
		let startupService = ChangingStartupServiceStub(iCloudAccountAvailable: false)
		let viewModel = makeViewModel(startupService)
		await viewModel.start()

		await startupService.setICloudAccountAvailable(true)
		await viewModel.appDidBecomeActive()

		#expect(viewModel.route == .splash)
	}

	@Test func listsViewModelLoadsListsFromInjectedService() async {
		let lists = Array(ShoppingList.samples.prefix(1))
		let viewModel = makeViewModel(listsDataService: ListsDataServiceImp(lists: lists))
		let listsViewModel = viewModel.makeListsViewModel()

		await listsViewModel.loadLists()

		#expect(listsViewModel.lists == lists)
	}

}
