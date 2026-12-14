import SwiftUI

/// Ekran detali

struct ListDetailView: View {

	@State private var viewModel: ListDetailViewModel

	init(viewModel: ListDetailViewModel) {
		self.viewModel = viewModel
	}

	var body: some View {
		itemsContent
			.safeAreaInset(edge: .top) {
				// Pasek nad listą, przypięty pod paskiem nawigacji – widoczny niezależnie od przewinięcia listy
				sublistsBar
			}
			.ignoresSafeArea(.keyboard, edges: .bottom)
			.navigationTitle(viewModel.list.name)
			.toolbar {
				sublistToolbarItems
			}

			// Create sublist alert
			.actionAlert(
				.newSublistAlertTitle,
				isPresented: $viewModel.isNewSublistAlertPresented,
				textInput: ActionAlert.TextInput(
					text: $viewModel.newSublistName,
					placeholder: .newSublistAlertNamePlaceholder
				),
				confirmTitle: .newSublistAlertAdd
			) {
				await viewModel.createSublist()
			}

			// Rename sublist alert
			.actionAlert(
				.renameSublistAlertTitle,
				isPresented: $viewModel.isRenameSublistAlertPresented,
				textInput: ActionAlert.TextInput(
					text: $viewModel.renamedSublistName,
					placeholder: .renameSublistAlertNamePlaceholder
				),
				confirmTitle: .renameSublistAlertSave
			) {
				await viewModel.renameSublist()
			}

			// Delete sublist confirmation alert
			.actionAlert(
				.deleteSublistAlertTitle(viewModel.selectedSublist?.name ?? ""),
				isPresented: $viewModel.isDeleteSublistAlertPresented,
				message: .deleteSublistAlertMessage,
				confirmTitle: .deleteSublistAlertDelete,
				confirmRole: .destructive
			) {
				await viewModel.confirmDeleteSublist()
			}
	}

	// MARK: - Przyciski sublisty w pasku nawigacji

	/// Zmiana nazwy i usuwanie – widoczne tylko, gdy wybrana jest sublista.
	@ToolbarContentBuilder
	private var sublistToolbarItems: some ToolbarContent {
		if viewModel.isSublistSelected {
			ToolbarItemGroup(placement: .topBarTrailing) {
				Button(.listDetailRenameSublist, systemImage: "pencil") {
					viewModel.renameSublistTapped()
				}
				Button(.listDetailDeleteSublist, systemImage: "trash", role: .destructive) {
					viewModel.deleteSublistTapped()
				}
			}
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

	// MARK: - Pasek sublist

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
		// margines o szerokości przycisku, więc ostatnia sublista da się przewinąć spod niego.
		.safeAreaInset(edge: .trailing, spacing: 0) {
			addSublistButton
		}
	}

	// MARK: - Przycisk dodawania sublisty

	private var addSublistButton: some View {
		CircleAddButton(title: .listDetailAddSublist) {
			viewModel.addSublistTapped()
		}
		.padding(.trailing, 16)
	}

	// MARK: - Przycisk sublisty

	private func sublistButton(_ sublist: ShoppingList) -> some View {
		Button(sublist.name) {
			viewModel.sublistTapped(sublist)
		}
		// Wybrana sublista wyróżniona szkłem w kolorze akcentu.
		.buttonStyle(.glass(viewModel.isSelected(sublist) ? .regular.tint(.accentColor) : .regular))
		.controlSize(.large)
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
