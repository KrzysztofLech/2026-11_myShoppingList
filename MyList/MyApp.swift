import SwiftUI

@main struct MyApp: App {

	private let persistence: PersistenceController
	private let startupService: any StartupService
	private let listsDataService: any ListsDataService

	init() {
		persistence = PersistenceController()
		startupService = StartupServiceImp(persistence: persistence)
		listsDataService = ListsDataServiceImp(persistence: persistence)
	}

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
