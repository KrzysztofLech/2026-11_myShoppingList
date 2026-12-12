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
			.ignoresSafeArea(.keyboard, edges: .bottom)
			.navigationTitle(viewModel.list.name)
			.alert(.newSublistAlertTitle, isPresented: $viewModel.isNewSublistAlertPresented) {
				newSublistAlertContent
			}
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
			}
			.padding(.horizontal, 16)
		}
		.scrollClipDisabled()	// Cienie przycisków ze szkła nie są przycinane na brzegach paska.
		// Przycisk przypięty do prawej krawędzi. Wstawka obszaru bezpiecznego dodaje treści przewijania
		// margines o szerokości przycisku, więc ostatnia pod-lista da się przewinąć spod niego.
		.safeAreaInset(edge: .trailing, spacing: 0) {
			addSublistButton
		}
	}

	// MARK: - Przycisk dodawania pod-listy

	private var addSublistButton: some View {
		CircleAddButton(title: .listDetailAddSublist) {
			viewModel.addSublistTapped()
		}
		.padding(.trailing, 16)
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

	// MARK: - Alert nowej pod-listy

	@ViewBuilder
	private var newSublistAlertContent: some View {
		TextField(text: $viewModel.newSublistName) {
			Text(.newSublistAlertNamePlaceholder)
		}
		Button(role: .cancel) {}
		Button(.newSublistAlertAdd) {
			Task {
				await viewModel.createSublist()
			}
		}
	}

}

#Preview {
	NavigationStack {
		ListDetailView(viewModel: ListDetailViewModel(list: ShoppingList.samples[0], listsDataService: ListsDataServiceImp()))
	}
}

#Preview("Empty") {
	NavigationStack {
		ListDetailView(viewModel: ListDetailViewModel(list: ShoppingList.samples[2], listsDataService: ListsDataServiceImp()))
	}
}
