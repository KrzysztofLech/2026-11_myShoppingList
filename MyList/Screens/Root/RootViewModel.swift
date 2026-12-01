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

	private let startupService: any StartupService

	init(startupService: any StartupService) {
		self.startupService = startupService
	}

	/// Czeka na przygotowanie startu i przechodzi do kolejnego ekranu.
	func start() async {
		do {
			try await startupService.prepare()
		} catch {
			// Zadanie anulowane (np. widok zniknął) – zostajemy na ekranie startowym.
			return
		}
		route = .lists
	}

}
