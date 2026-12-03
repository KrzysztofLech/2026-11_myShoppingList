import SwiftUI

/// Ekran z listami głównymi i przyciskiem dodania nowej listy.

struct ListsView: View {

	@State private var viewModel: ListsViewModel

	init(viewModel: ListsViewModel) {
		self.viewModel = viewModel		
	}

	var body: some View {
		NavigationStack {
			List {
				Section {
					ForEach(viewModel.lists) { list in
						listRow(list)
					}
					.onDelete { offsets in
						Task {
							await viewModel.deleteLists(at: offsets)
						}
					}
				}
			}
			// Przycisk poza listą, przypięty do dołu ekranu – widoczny niezależnie od przewinięcia.
			.safeAreaInset(edge: .bottom) {
				addListButton
			}
			.navigationTitle(.listsTitle)
			.task {
				await viewModel.loadLists()
			}
			.alert(.newListAlertTitle, isPresented: $viewModel.isNewListAlertPresented) {
				newListAlertContent
			}
		}
	}

	// MARK: - Wiersz listy

	private func listRow(_ list: ShoppingList) -> some View {
		Button {
			viewModel.selectList(list)
		} label: {
			Text(list.name)
				.foregroundStyle(.primary)
		}
	}

	// MARK: - Przycisk dodawania listy

	private var addListButton: some View {
		Button(.listsAddList, systemImage: "plus") {
			viewModel.addListTapped()
		}
		.labelStyle(.iconOnly)
		.font(.title2)
		.buttonStyle(.glassProminent)
		.buttonBorderShape(.circle)
		.controlSize(.large)
		.padding(.bottom, 8)
	}

	// MARK: - Alert nowej listy

	@ViewBuilder
	private var newListAlertContent: some View {
		TextField(text: $viewModel.newListName) {
			Text(.newListAlertNamePlaceholder)
		}
		Button(role: .cancel) {
			viewModel.cancelNewList()
		}
		Button(.newListAlertAdd) {
			viewModel.createList()
		}
	}

}

#Preview {
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp()))
}

#Preview("Empty") {
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp()))
}
