import SwiftUI

/// Widok główny okna: pokazuje ekran wskazany przez `RootViewModel`.

struct RootView: View {

	@State private var viewModel: RootViewModel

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
	}

}

#Preview {
	RootView(viewModel: RootViewModel(startupService: StartupServiceImp()))
}
