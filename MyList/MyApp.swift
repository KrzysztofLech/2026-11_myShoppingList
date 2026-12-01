import SwiftUI

@main struct MyApp: App {

	// Wszystkie serwisy aplikacji tworzone w jednym miejscu.
	private let startupService: any StartupService = StartupServiceImp()

	var body: some Scene {
		WindowGroup {
			RootView(viewModel: RootViewModel(startupService: startupService))
		}
	}

}
