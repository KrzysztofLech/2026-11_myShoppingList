import SwiftUI

/// Okrągły przycisk z ikoną „+” do dodawania nowego elementu (listy, sublisty, pozycji).
/// Ikonę można podmienić, np. na `checkmark` przy zapisie edytowanej pozycji.

struct CircleAddButton: View {

	let title: LocalizedStringResource
	var systemImage = "plus"
	let action: () -> Void

	var body: some View {
		Button(title, systemImage: systemImage, action: action)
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
