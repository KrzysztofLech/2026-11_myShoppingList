import SwiftUI

/// Ekran z listami

struct ListsView: View {

	var body: some View {
		ZStack {
			Color.yellow
				.ignoresSafeArea()

			Text(.listsTitle)
				.font(.largeTitle)
				.foregroundStyle(.black)
		}
	}

}

#Preview {
	ListsView()
}
