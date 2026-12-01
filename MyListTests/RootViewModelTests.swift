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

	@Test func initialRouteIsSplash() {
		let viewModel = RootViewModel(startupService: StartupServiceStub())

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func startSwitchesToListsWhenICloudAccountIsAvailable() async {
		let viewModel = RootViewModel(startupService: StartupServiceStub())

		await viewModel.start()

		#expect(viewModel.route == .lists)
		#expect(viewModel.isICloudAlertPresented == false)
	}

	@Test func startShowsAlertWhenICloudAccountIsUnavailable() async {
		let viewModel = RootViewModel(startupService: StartupServiceStub(iCloudAccountAvailable: false))

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func failedICloudAccountCheckShowsAlert() async {
		let viewModel = RootViewModel(startupService: StartupServiceStub(error: CancellationError()))

		await viewModel.start()

		#expect(viewModel.route == .splash)
		#expect(viewModel.isICloudAlertPresented)
	}

	@Test func continueWithoutICloudSwitchesToLists() async {
		let viewModel = RootViewModel(startupService: StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()

		viewModel.continueWithoutICloud()

		#expect(viewModel.route == .lists)
	}

	@Test func signInToICloudKeepsSplash() async {
		let viewModel = RootViewModel(startupService: StartupServiceStub(iCloudAccountAvailable: false))
		await viewModel.start()

		viewModel.signInToICloud()

		#expect(viewModel.route == .splash)
	}

}
