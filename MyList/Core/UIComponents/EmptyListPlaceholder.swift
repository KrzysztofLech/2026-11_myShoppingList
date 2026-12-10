import SwiftUI

/// Grafika pokazywana w miejscu pustej listy. Roboczo ikona; docelowa grafika dojdzie z projektem w Figma.

struct EmptyListPlaceholder: View {

	var body: some View {
		Image(systemName: "cart")
			.font(.system(size: 80))
			.foregroundStyle(.secondary)
			.accessibilityLabel(Text(.emptyListPlaceholderLabel))
			.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

}

#Preview {
	EmptyListPlaceholder()
}
