import SwiftUI

/// Ekran startowy wyświetlany przy uruchomieniu aplikacji.

struct SplashView: View {

	var body: some View {
		ZStack {
			Color.purple
				.ignoresSafeArea()

			Text(.splashTitle)
				.font(.largeTitle)
				.bold()
				.foregroundStyle(.black)
		}
	}

}

#Preview {
	SplashView()
}
