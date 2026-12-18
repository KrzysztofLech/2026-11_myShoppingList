import SwiftUI

/// Ekran startowy wyświetlany przy uruchomieniu aplikacji.

struct SplashView: View {

	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			animatedBackground

			Text(.splashTitle)
				.font(.largeTitle)
				.bold()
				.foregroundStyle(.white)
		}
	}

	// MARK: - Tło

	/// Gradient mesh, którego środkowe punkty powoli falują. Przy ograniczonym ruchu gradient stoi w miejscu.
	private var animatedBackground: some View {
		TimelineView(.animation(paused: reduceMotion)) { context in
			meshGradient(time: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate)
				.ignoresSafeArea()
		}
	}

	/// Siatka 3×3: śliwka w różnych odcieniach i malinowy akcent w rogu. Narożniki stoją w miejscu,
	/// pozostałe punkty krążą po małych okręgach – każdy w innym tempie, więc ruch się nie powtarza.
	private func meshGradient(time: TimeInterval) -> MeshGradient {
		func wave(_ speed: Double, _ phase: Double) -> Float {
			Float(sin(time * speed + phase)) * 0.08
		}

		return MeshGradient(
			width: 3,
			height: 3,
			points: [
				[0, 0], [0.5 + wave(0.6, 0), 0], [1, 0],
				[0, 0.5 + wave(0.5, 1)], [0.5 + wave(0.7, 2), 0.5 + wave(0.4, 3)], [1, 0.5 + wave(0.55, 4)],
				[0, 1], [0.5 + wave(0.45, 5), 1], [1, 1],
			],
			colors: [
				Self.lightPlum, Self.plum, Self.darkPlum,
				Self.plum, Color(.splashBackground), Self.darkPlum,
				Self.darkPlum, Self.plum, Self.raspberry,
			]
		)
	}

	// MARK: - Kolory gradientu

	// Te same odcienie w trybie jasnym i ciemnym – biały tytuł ma na nich wysoki kontrast.
	private static let lightPlum = Color(red: 0x9B / 255, green: 0x5C / 255, blue: 0xF0 / 255)
	private static let plum = Color(red: 0x5A / 255, green: 0x26 / 255, blue: 0xB8 / 255)
	private static let darkPlum = Color(red: 0x2E / 255, green: 0x0F / 255, blue: 0x6B / 255)
	private static let raspberry = Color(red: 0xC2 / 255, green: 0x48 / 255, blue: 0x9A / 255)

}

#Preview {
	SplashView()
}
