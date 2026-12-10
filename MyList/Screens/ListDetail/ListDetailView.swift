import SwiftUI

/// Ekran detali

struct ListDetailView: View {

	@State private var viewModel: ListDetailViewModel

	init(viewModel: ListDetailViewModel) {
		self.viewModel = viewModel
	}

	var body: some View {
		itemsContent
			.safeAreaInset(edge: .bottom) {
				// Pasek pod listą, przypięty do dołu ekranu – widoczny niezależnie od przewinięcia listy
				sublistsBar
			}
			.navigationTitle(viewModel.list.name)
	}

	// MARK: - Pozycje

	@ViewBuilder
	private var itemsContent: some View {
		if viewModel.items.isEmpty {
			EmptyListPlaceholder()
		} else {
			List(viewModel.items) { item in
				itemRow(item)
			}
		}
	}

	// MARK: - Wiersz pozycji listy

	private func itemRow(_ item: ShoppingItem) -> some View {
		Text(item.name)
			.foregroundStyle(item.isChecked ? .secondary : .primary)
	}

	// MARK: - Pasek pod-list

	private var sublistsBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: nil) {
				ForEach(viewModel.sublists) { sublist in
					sublistButton(sublist)
				}
				CircleAddButton(title: .listDetailAddSublist) {
					viewModel.addSublistTapped()
				}
			}
			.padding(.horizontal)
		}
		.scrollClipDisabled()	// Cienie przycisków ze szkła nie są przycinane na brzegach paska.
	}

	// MARK: - Przycisk pod-listy

	private func sublistButton(_ sublist: ShoppingList) -> some View {
		Button(sublist.name) {
			viewModel.sublistTapped(sublist)
		}
		// Wybrana pod-lista wyróżniona szkłem w kolorze akcentu.
		.buttonStyle(.glass(viewModel.isSelected(sublist) ? .regular.tint(.accentColor) : .regular))
		.controlSize(.large)
	}

}

#Preview {
	NavigationStack {
		ListDetailView(viewModel: ListDetailViewModel(list: ShoppingList.samples[0]))
	}
}

#Preview("Empty") {
	NavigationStack {
		ListDetailView(viewModel: ListDetailViewModel(list: ShoppingList.samples[2]))
	}
}
