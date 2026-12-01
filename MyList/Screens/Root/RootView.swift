import CloudKit
import SwiftUI

/// Widok główny okna: pokazuje ekran wskazany przez `RootViewModel`.

struct RootView: View {

	@State private var viewModel: RootViewModel
	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.openURL) private var openURL

	init(viewModel: RootViewModel) {
		_viewModel = State(initialValue: viewModel)
	}

	var body: some View {
		Group {
			switch viewModel.route {
			case .splash:
				SplashView()
			case .lists:
				ListsView()
			}
		}
		.task {
			await viewModel.start()
		}
		.task(id: scenePhase) {
			guard scenePhase == .active else {
				return
			}

			await viewModel.appDidBecomeActive()
		}
		.alert("iCloud Unavailable", isPresented: $viewModel.isICloudAlertPresented) {
			Button("Continue Without Sync") {
				viewModel.continueWithoutICloud()
			}
			Button("Sign In to iCloud") {
				viewModel.signInToICloud()
				openSettings()
			}
		} message: {
			Text(
				"""
				You're not signed in to iCloud. Your lists won't sync between your devices and \
				you won't be able to share them. Data will be stored only on this device. \
				To sign in, go to Settings → [your name] → iCloud.
				"""
			)
		}
	}

	/// Otwiera aplikację Ustawienia; iOS nie udostępnia publicznego linku bezpośrednio do ustawień iCloud.
	private func openSettings() {
		guard let url = URL(string: UIApplication.openSettingsURLString) else {
			return
		}

		openURL(url)
	}

}

#Preview("iCloud available") {
	RootView(viewModel: RootViewModel(startupService: StartupServiceImp(accountStatus: { .available })))
}

#Preview("iCloud unavailable") {
	RootView(viewModel: RootViewModel(startupService: StartupServiceImp(accountStatus: { .noAccount })))
}
