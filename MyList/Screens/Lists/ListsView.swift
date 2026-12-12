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
				}
			}
			// Przycisk poza listą, przypięty do dołu ekranu – widoczny niezależnie od przewinięcia.
			.safeAreaInset(edge: .bottom) {
				addListButton
			}
			.ignoresSafeArea(.keyboard, edges: .bottom)
			.navigationTitle(.listsTitle)
			.navigationDestination(for: ShoppingList.self) { list in
				ListDetailView(viewModel: viewModel.makeListDetailViewModel(for: list))
			}
			.task {
				await viewModel.loadLists()
			}
			.alert(.newListAlertTitle, isPresented: $viewModel.isNewListAlertPresented) {
				newListAlertContent
			}
			.alert(
				deleteListAlertTitle,
				isPresented: $viewModel.isDeleteListAlertPresented,
				presenting: viewModel.listPendingDeletion
			) { _ in
				deleteListAlertActions
			} message: { _ in
				Text(.deleteListAlertMessage)
			}
		}
	}

	// MARK: - Wiersz listy

	private func listRow(_ list: ShoppingList) -> some View {
		NavigationLink(list.name, value: list)
			.swipeActions {
				deleteListButton(list)
			}
			// Przycisk przesunięcia chowa się po dotknięciu, więc wiersz czekający na potwierdzenie
			// usunięcia jest wyróżniony, dopóki alert jest widoczny.
			.listRowBackground(viewModel.listPendingDeletion?.id == list.id ? Color.red.opacity(0.2) : nil)
	}

	// MARK: - Przycisk usuwania listy

	/// Bez roli `.destructive`, bo ta od razu usuwa wiersz z ekranu, zanim użytkownik potwierdzi.
	private func deleteListButton(_ list: ShoppingList) -> some View {
		Button(.listsDelete, systemImage: "trash") {
			viewModel.deleteListTapped(list)
		}
		.tint(.red)
	}

	// MARK: - Przycisk dodawania listy

	private var addListButton: some View {
		CircleAddButton(title: .listsAddList) {
			viewModel.addListTapped()
		}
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
			Task {
				await viewModel.createList()
			}
		}
	}

	// MARK: - Alert usuwania listy

	private var deleteListAlertTitle: Text {
		Text(.deleteListAlertTitle(viewModel.listPendingDeletion?.name ?? ""))
	}

	@ViewBuilder
	private var deleteListAlertActions: some View {
		Button(.deleteListAlertDelete, role: .destructive) {
			Task {
				await viewModel.confirmDeleteList()
			}
		}
		Button(role: .cancel) {
			viewModel.cancelDeleteList()
		}
	}

}

#Preview {
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp()))
}

#Preview("Empty") {
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp()))
}
