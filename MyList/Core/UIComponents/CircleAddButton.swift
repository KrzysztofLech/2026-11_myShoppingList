import SwiftUI

/// Okrągły przycisk z ikoną „+” do dodawania nowego elementu (listy, pod-listy).

struct CircleAddButton: View {

	let title: LocalizedStringResource
	let action: () -> Void

	var body: some View {
		Button(title, systemImage: "plus", action: action)
			.labelStyle(.iconOnly)
			.font(.title2)
			.buttonStyle(.glassProminent)
			.buttonBorderShape(.circle)
			.controlSize(.large)
	}

}

#Preview {
	CircleAddButton(title: .listsAddList) {}
}
