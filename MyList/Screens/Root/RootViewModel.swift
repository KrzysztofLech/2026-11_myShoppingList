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

	/// Domyślny minimalny czas wyświetlania ekranu startowego.
	static let defaultMinimumSplashDuration: Duration = .seconds(1)

	private(set) var route: Route = .splash

	private let minimumSplashDuration: Duration

	init(minimumSplashDuration: Duration = RootViewModel.defaultMinimumSplashDuration) {
		self.minimumSplashDuration = minimumSplashDuration
	}

	/// Przygotowuje start aplikacji i przechodzi do kolejnego ekranu.
	func start() async {
		do {
			try await Task.sleep(for: minimumSplashDuration)
		} catch {
			// Zadanie anulowane (np. widok zniknął) – zostajemy na ekranie startowym.
			return
		}
		route = .lists
	}

}
