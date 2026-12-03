import CloudKit
import SwiftUI

/// Widok główny okna: pokazuje ekran wskazany przez `RootViewModel`.

struct RootView: View {

	@State private var viewModel: RootViewModel

	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.openURL) private var openURL

	init(viewModel: RootViewModel) {
		self.viewModel = viewModel
	}

	var body: some View {
		Group {
			switch viewModel.route {
			case .splash:
				SplashView()
			case .lists:
				ListsView(viewModel: viewModel.makeListsViewModel())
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
		.alert(.iCloudAlertTitle, isPresented: $viewModel.isICloudAlertPresented) {
			Button(.iCloudAlertContinueWithoutSync) {
				viewModel.continueWithoutICloud()
			}
			Button(.iCloudAlertSignIn) {
				viewModel.signInToICloud()
				openSettings()
			}
		} message: {
			Text(.iCloudAlertMessage)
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
	RootView(
		viewModel: RootViewModel(
			startupService: StartupServiceImp(accountStatus: { .available }),
			listsDataService: ListsDataServiceImp()
		)
	)
}

#Preview("iCloud unavailable") {
	RootView(
		viewModel: RootViewModel(
			startupService: StartupServiceImp(accountStatus: { .noAccount }),
			listsDataService: ListsDataServiceImp()
		)
	)
}
