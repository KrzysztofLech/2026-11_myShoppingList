import Testing

@testable import MyList

@MainActor
struct RootViewModelTests {

	/// Zaślepka serwisu startu z kontrolowanym wynikiem `prepare()`.
	private struct StartupServiceStub: StartupService {

		let error: (any Error)?

		func prepare() async throws {
			if let error {
				throw error
			}
		}

	}

	@Test func initialRouteIsSplash() {
		let viewModel = RootViewModel(startupService: StartupServiceStub(error: nil))

		#expect(viewModel.route == .splash)
	}

	@Test func startSwitchesToListsWhenStartupIsPrepared() async {
		let viewModel = RootViewModel(startupService: StartupServiceStub(error: nil))

		await viewModel.start()

		#expect(viewModel.route == .lists)
	}

	@Test func failedStartupKeepsSplash() async {
		let viewModel = RootViewModel(startupService: StartupServiceStub(error: CancellationError()))

		await viewModel.start()

		#expect(viewModel.route == .splash)
	}

}
