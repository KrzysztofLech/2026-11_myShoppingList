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
			guard scenePhase == .active else { return }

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
		.alert(.dataLoadAlertTitle, isPresented: $viewModel.isDataLoadAlertPresented) {
			dataLoadAlertActions
		} message: {
			Text(.dataLoadAlertMessage)
		}
		.actionAlert(
			.resetDataAlertTitle,
			isPresented: $viewModel.isResetDataAlertPresented,
			message: .resetDataAlertMessage,
			confirmTitle: .resetDataAlertStartOver,
			confirmRole: .destructive
		) {
			await viewModel.confirmStartOver()
		} onCancel: {
			viewModel.cancelStartOver()
		}
	}

	// MARK: - Alert błędu ładowania danych

	/// Przyciski ponownej próby załadowania danych i rozpoczęcia od nowa.
	@ViewBuilder
	private var dataLoadAlertActions: some View {
		Button(.dataLoadAlertRetry) {
			Task {
				await viewModel.retryDataLoad()
			}
		}
		// Bez roli `.destructive` – inaczej system dodaje „Anuluj”, który zostawiłby pusty ekran startowy.
		// Ostrzeżenie pokazuje dopiero pytanie o potwierdzenie.
		Button(.dataLoadAlertStartOver) {
			viewModel.startOverTapped()
		}
	}

	// MARK: - Ustawienia

	/// Otwiera aplikację Ustawienia; iOS nie udostępnia publicznego linku bezpośrednio do ustawień iCloud.
	private func openSettings() {
		guard let url = URL(string: UIApplication.openSettingsURLString) else { return }

		openURL(url)
	}

}

#Preview("iCloud available") {
	RootView(
		viewModel: RootViewModel(
			startupService: StartupServiceImp(loadStores: { _ in }, accountStatus: { .available }),
			listsDataService: ListsDataServiceImp.preview
		)
	)
}

#Preview("iCloud unavailable") {
	RootView(
		viewModel: RootViewModel(
			startupService: StartupServiceImp(loadStores: { _ in }, accountStatus: { .noAccount }),
			listsDataService: ListsDataServiceImp.preview
		)
	)
}

#Preview("Data load failed") {
	RootView(
		viewModel: RootViewModel(
			// Ładowanie zawsze się nie udaje; „Zacznij od nowa” prowadzi do pustego ekranu list.
			startupService: StartupServiceImp(
				loadStores: { _ in throw PersistenceError.storeLoadFailed(CocoaError(.fileReadCorruptFile)) },
				accountStatus: { .available }
			),
			listsDataService: ListsDataServiceImp.preview(lists: [])
		)
	)
}
