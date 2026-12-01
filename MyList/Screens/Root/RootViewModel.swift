import Observation

/// Decyduje, który ekran pokazać po uruchomieniu aplikacji.

@MainActor
@Observable
final class RootViewModel {

	/// Ekran aktualnie pokazywany w oknie.
	enum Route: Equatable {
		case splash
		case lists
	}

	private(set) var route: Route = .splash

	/// Czy pokazać alert o braku konta iCloud.
	var isICloudAlertPresented = false

	private let startupService: any StartupService

	init(startupService: any StartupService) {
		self.startupService = startupService
	}

	/// Sprawdza konto iCloud.
	/// Przy dostępnym koncie przechodzi do kolejnego ekranu, w przeciwnym razie pokazuje alert.
	func start() async {
		let isICloudAccountAvailable: Bool
		do {
			isICloudAccountAvailable = try await startupService.isICloudAccountAvailable()
		} catch {
			// Nie udało się sprawdzić konta – traktujemy je jak niedostępne, żeby nie blokować ekranu startowego.
			AppLogger.error("iCloud account check failed: \(error)")
			isICloudAccountAvailable = false
		}

		guard isICloudAccountAvailable else {
			AppLogger.warning("iCloud account unavailable")
			isICloudAlertPresented = true
			return
		}

		AppLogger.success("iCloud account available")
		route = .lists
	}

	/// Użytkownik akceptuje pracę bez synchronizacji iCloud.
	func continueWithoutICloud() {
		AppLogger.info("UI: tapped 'Continue Without Sync'")
		route = .lists
	}

	/// Użytkownik wybiera zalogowanie do iCloud.
	func signInToICloud() {
		AppLogger.info("UI: tapped 'Sign In to iCloud'")
		// TODO(step-3): otworzyć Ustawienia i po powrocie do aplikacji ponownie sprawdzić konto iCloud
	}

}
