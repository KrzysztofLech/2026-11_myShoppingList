import SwiftUI

/// Wygląd pozycji listy zakupów: nieodhaczona pogrubiona w kolorze akcentu, odhaczona jaśniejsza
/// i cieńsza, z ptaszkiem po prawej. Zmiana koloru i grubości nazwy jest animowana.

struct ShoppingItemLabel: View {

	let name: String
	let isChecked: Bool

	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 8) {
			nameText
			if isChecked {
				checkmarkIcon
			}
		}
		// Ptaszek w tym samym kolorze co nazwa.
		.foregroundStyle(itemStyle)
		.animation(.default, value: isChecked)
		// Nazwa i ukryta ikona czytane jako jeden element; odhaczona pozycja ma wartość „Odhaczone”.
		.accessibilityElement(children: .combine)
		.accessibilityValue(isChecked ? Text(.shoppingItemLabelChecked) : Text(verbatim: ""))
	}

	/// Śliwkowy kolor akcentu; odhaczona pozycja w jego jaśniejszym odcieniu.
	private var itemStyle: AnyShapeStyle {
		isChecked ? AnyShapeStyle(Color.accentColor.secondary) : AnyShapeStyle(Color.accentColor)
	}

	// MARK: - Nazwa pozycji

	/// Bez stałego rozmiaru czcionki – działa Dynamic Type. Długa nazwa zawija się przed ikoną.
	private var nameText: some View {
		Text(name)
			.fontWeight(isChecked ? .regular : .semibold)
			.frame(maxWidth: .infinity, alignment: .leading)
	}

	// MARK: - Ikona odhaczenia

	/// Pojawia się i znika bez animacji – w chwili odhaczenia wiersz jest przesunięty, a ptaszek poza ekranem.
	private var checkmarkIcon: some View {
		Image(systemName: "checkmark")
			.fontWeight(.semibold)
			.accessibilityHidden(true)
			.transition(.identity)
	}

}

#Preview {
	List {
		ShoppingItemLabel(name: "Mleko", isChecked: false)
		ShoppingItemLabel(name: "Chleb", isChecked: true)
		ShoppingItemLabel(
			name: "Ser żółty w plastrach, najlepiej gouda albo edamski, opakowanie około 300 gramów",
			isChecked: false
		)
		ShoppingItemLabel(
			name: "Pomidory malinowe, ogórki gruntowe, rzodkiewka i szczypiorek na sałatkę na weekend",
			isChecked: true
		)
	}
	.scrollContentBackground(.hidden)
	.background { GlowBackground() }
}
