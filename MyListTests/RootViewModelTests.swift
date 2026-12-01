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

	/// Tworzy ViewModel bez minimalnego czasu ekranu startowego, żeby testy nie czekały.
	private func makeViewModel(
		_ startupService: StartupServiceStub = StartupServiceStub(),
		minimumSplashDuration: Duration = .zero
	) -> RootViewModel {
		RootViewModel(startupService: startupService, minimumSplashDuration: minimumSplashDuration)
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

}
