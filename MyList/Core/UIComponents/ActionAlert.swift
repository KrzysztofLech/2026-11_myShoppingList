import SwiftUI

/// Uniwersalny alert akcji: tytuł, opcjonalny opis, opcjonalne pole tekstowe, przycisk zatwierdzenia i „Anuluj”.
/// Służy do tworzenia i zmiany nazwy (z polem tekstowym) oraz do potwierdzania usunięcia (z rolą `.destructive`).

struct ActionAlert: ViewModifier {

	/// Pole tekstowe alertu: edytowana wartość i podpowiedź widoczna w pustym polu.
	struct TextInput {
		let text: Binding<String>
		let placeholder: LocalizedStringResource
	}

	let title: LocalizedStringResource
	@Binding var isPresented: Bool
	let message: LocalizedStringResource?
	let textInput: TextInput?
	let confirmTitle: LocalizedStringResource
	let confirmRole: ButtonRole?
	let onConfirm: () async -> Void
	let onCancel: () -> Void

	func body(content: Content) -> some View {
		content
			.alert(Text(title), isPresented: $isPresented) {
				alertActions
			} message: {
				alertMessage
			}
	}

	// MARK: - Pole i przyciski

	@ViewBuilder
	private var alertActions: some View {
		if let textInput {
			TextField(text: textInput.text) {
				Text(textInput.placeholder)
			}
		}
		Button(confirmTitle, role: confirmRole) {
			Task {
				await onConfirm()
			}
		}
		Button(role: .cancel) {
			onCancel()
		}
	}

	// MARK: - Opis

	@ViewBuilder
	private var alertMessage: some View {
		if let message {
			Text(message)
		}
	}

}

extension View {

	/// Pokazuje `ActionAlert`; `message` i `textInput` są opcjonalne, `onCancel` domyślnie nic nie robi.
	func actionAlert(
		_ title: LocalizedStringResource,
		isPresented: Binding<Bool>,
		message: LocalizedStringResource? = nil,
		textInput: ActionAlert.TextInput? = nil,
		confirmTitle: LocalizedStringResource,
		confirmRole: ButtonRole? = nil,
		onConfirm: @escaping () async -> Void,
		onCancel: @escaping () -> Void = {}
	) -> some View {
		modifier(
			ActionAlert(
				title: title,
				isPresented: isPresented,
				message: message,
				textInput: textInput,
				confirmTitle: confirmTitle,
				confirmRole: confirmRole,
				onConfirm: onConfirm,
				onCancel: onCancel
			)
		)
	}

}

#Preview("Text input") {
	Color.clear
		.actionAlert(
			.newListAlertTitle,
			isPresented: .constant(true),
			textInput: ActionAlert.TextInput(text: .constant(""), placeholder: .newListAlertNamePlaceholder),
			confirmTitle: .newListAlertAdd
		) {}
}

#Preview("Confirmation") {
	Color.clear
		.actionAlert(
			.deleteListAlertTitle(ShoppingList.samples[0].name),
			isPresented: .constant(true),
			message: .deleteListAlertMessage,
			confirmTitle: .deleteListAlertDelete,
			confirmRole: .destructive
		) {}
}
