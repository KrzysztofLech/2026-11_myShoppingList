import SwiftUI

/// Warunkowe włączanie przeciągania elementów w kontenerze `reorderContainer`.

extension DynamicViewContent {

	/// Oznacza zawartość jako przesuwalną tylko, gdy `isEnabled` jest `true`. Parametr `isEnabled` kontenera
	/// `reorderContainer` nie blokuje podniesienia elementu (iOS 27), więc przy wyłączonym przesuwaniu
	/// zawartość w ogóle nie dostaje modyfikatora `reorderable()`.
	@ViewBuilder
	func reorderable(isEnabled: Bool) -> some View {
		if isEnabled {
			reorderable()
		} else {
			self
		}
	}

}
