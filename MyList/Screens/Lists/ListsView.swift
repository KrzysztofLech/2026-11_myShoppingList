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

			.actionAlert(
				.newListAlertTitle,
				isPresented: $viewModel.isNewListAlertPresented,
				textInput: ActionAlert.TextInput(
					text: $viewModel.newListName,
					placeholder: .newListAlertNamePlaceholder
				),
				confirmTitle: .newListAlertAdd
			) {
				await viewModel.createList()
			} onCancel: {
				viewModel.cancelNewList()
			}

			.actionAlert(
				.renameListAlertTitle,
				isPresented: $viewModel.isRenameListAlertPresented,
				textInput: ActionAlert.TextInput(
					text: $viewModel.renamedListName,
					placeholder: .renameListAlertNamePlaceholder
				),
				confirmTitle: .renameListAlertSave
			) {
				await viewModel.renameList()
			} onCancel: {
				viewModel.cancelRenameList()
			}

			.actionAlert(
				.deleteListAlertTitle(viewModel.listPendingDeletion?.name ?? ""),
				isPresented: $viewModel.isDeleteListAlertPresented,
				message: .deleteListAlertMessage,
				confirmTitle: .deleteListAlertDelete,
				confirmRole: .destructive
			) {
				await viewModel.confirmDeleteList()
			} onCancel: {
				viewModel.cancelDeleteList()
			}
		}
	}

	// MARK: - Wiersz listy

	private func listRow(_ list: ShoppingList) -> some View {
		NavigationLink(list.name, value: list)
			.swipeActions {
				deleteListButton(list)
				renameListButton(list)
			}
			// Przycisk przesunięcia chowa się po dotknięciu, więc wiersz czekający na potwierdzenie
			// usunięcia jest wyróżniony, dopóki alert jest widoczny.
			.listRowBackground(viewModel.listPendingDeletion?.id == list.id ? Color.red.opacity(0.2) : nil)
	}

	// MARK: - Przycisk zmiany nazwy listy

	private func renameListButton(_ list: ShoppingList) -> some View {
		Button(.listsRename, systemImage: "pencil") {
			viewModel.renameListTapped(list)
		}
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

}

#Preview {
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp()))
}

#Preview("Empty") {
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp()))
}
