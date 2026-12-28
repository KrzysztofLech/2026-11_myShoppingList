import SwiftUI

@main struct MyApp: App {

	// Wszystkie serwisy aplikacji tworzone w jednym miejscu.
	private let startupService: any StartupService = StartupServiceImp()
	// TODO(step-CD3): magazyn na dysku ładowany na ekranie startowym
	private let listsDataService: any ListsDataService = ListsDataServiceImp.preview(lists: [])

	var body: some Scene {
		WindowGroup {
			RootView(
				viewModel: RootViewModel(
					startupService: startupService,
					listsDataService: listsDataService
				)
			)
		}
	}

}
