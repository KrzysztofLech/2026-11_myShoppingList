import SwiftUI

/// Ekran startowy wyświetlany przy uruchomieniu aplikacji.

struct SplashView: View {

	var body: some View {
		ZStack {
			Color.white
				.ignoresSafeArea()

			Text("My Shopping List")
				.font(.largeTitle)
				.bold()
				.foregroundStyle(.black)
		}
	}

}

#Preview {
	SplashView()
}
