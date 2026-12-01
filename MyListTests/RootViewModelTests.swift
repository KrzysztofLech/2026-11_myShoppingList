import Testing

@testable import MyList

@MainActor
struct RootViewModelTests {

	@Test func initialRouteIsSplash() {
		let viewModel = RootViewModel(minimumSplashDuration: .zero)

		#expect(viewModel.route == .splash)
	}

	@Test func startSwitchesToListsAfterMinimumDuration() async {
		let viewModel = RootViewModel(minimumSplashDuration: .milliseconds(10))

		await viewModel.start()

		#expect(viewModel.route == .lists)
	}

	@Test func cancelledStartKeepsSplash() async {
		// Długi czas, żeby anulowanie na pewno nastąpiło przed jego upływem.
		let viewModel = RootViewModel(minimumSplashDuration: .seconds(60))
		let task = Task { await viewModel.start() }

		task.cancel()
		await task.value

		#expect(viewModel.route == .splash)
	}

	@Test func defaultMinimumSplashDurationIsOneSecond() {
		#expect(RootViewModel.defaultMinimumSplashDuration == .seconds(1))
	}

}
