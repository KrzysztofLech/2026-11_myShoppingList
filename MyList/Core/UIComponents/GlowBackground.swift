import SwiftUI

/// Tło ekranów z listami: śliwkowa poświata u góry, przechodząca w jednolite tło listy.
/// Szklane paski (nawigacji, sublist) przejmują jej odcień.

struct GlowBackground: View {

	var body: some View {
		LinearGradient(
			stops: [
				.init(color: Color(.listBackgroundGlow), location: 0),
				.init(color: Color(.listBackground), location: 0.4),
			],
			startPoint: .top,
			endPoint: .bottom
		)
		.ignoresSafeArea()
	}

}

#Preview {
	GlowBackground()
}
