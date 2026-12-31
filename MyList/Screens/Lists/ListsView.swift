import SwiftUI

/// Ekran z listami głównymi i przyciskiem dodania nowej listy.

struct ListsView: View {

	@State private var viewModel: ListsViewModel

	init(viewModel: ListsViewModel) {
		self.viewModel = viewModel		
	}

	var body: some View {
		NavigationStack(path: $viewModel.navigationPath) {
			List {
				Section {
					ForEach(viewModel.lists) { list in
						listRow(list)
					}
					// Przesuwanie listy w inne miejsce - gdy jest więcej niż jedna
					.reorderable(isEnabled: viewModel.canReorderLists)
				}
			}
			.reorderContainer(for: ShoppingList.self) { difference in
				moveLists(difference)
			}
			// Śliwkowa poświata zamiast systemowej szarości – białe wiersze odcinają się od tła.
			.scrollContentBackground(.hidden)
			.background { GlowBackground() }

			// Systemowy wskaźnik pobierania, dopóki pierwsze listy nie przyjdą z serwisu; przy ponownym
			// pobieraniu (np. po powrocie z detali) widoczne listy zostają bez wskaźnika.
			.overlay {
				if viewModel.isLoading && viewModel.lists.isEmpty {
					ProgressView()
				}
			}

			// Przycisk poza listą, przypięty do dołu ekranu – widoczny niezależnie od przewinięcia.
			.safeAreaInset(edge: .bottom) {
				addListButton
			}
			.ignoresSafeArea(.keyboard, edges: .bottom)

			.navigationTitle(.listsTitle)
			// Nawigacja po identyfikatorze listy – ekran detali sam pobiera jej aktualne dane z serwisu.
			.navigationDestination(for: ShoppingList.ID.self) { listID in
				ListDetailView(viewModel: viewModel.makeListDetailViewModel(listID: listID))
			}
			.task {
				await viewModel.loadLists()
			}

			// Zmiany z iCloud odświeżają listy na bieżąco.
			.task {
				await viewModel.observeRemoteChanges()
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

	// MARK: - Zmiana kolejności list

	/// Przekazuje upuszczenie przeciąganych list do ViewModelu: przed którą listę trafiają (`nil` – na koniec).
	/// `Task.immediate` ustawia nową kolejność jeszcze w trakcie upuszczenia (do pierwszego `await`), a zapis
	/// w serwisie trwa dalej w tle. Zwykły `Task` zmieniałby listy chwilę później – przesuwane wiersze na moment
	/// wracały na stare miejsca i znikały.
	private func moveLists(_ difference: ReorderDifference<UUID, ReorderableSingleCollectionIdentifier>) {
		let beforeListID: UUID? =
			switch difference.destination.position {
			case .before(let listID): listID
			case .end: nil
			}
		Task.immediate {
			await viewModel.listsMoved(difference.sources, before: beforeListID)
		}
	}

	// MARK: - Wiersz listy

	private func listRow(_ list: ShoppingList) -> some View {
		NavigationLink(list.name, value: list.id)
			.swipeActions {
				deleteListButton(list)
				renameListButton(list)
			}
			.contextMenu {
				listContextMenuContent(list)
			}
			// Przycisk przesunięcia chowa się po dotknięciu, więc wiersz czekający na potwierdzenie
			// usunięcia jest wyróżniony, dopóki alert jest widoczny.
			.listRowBackground(viewModel.listPendingDeletion?.id == list.id ? Color.red.opacity(0.2) : nil)
	}

	// MARK: - Menu kontekstowe wiersza listy

	@ViewBuilder
	private func listContextMenuContent(_ list: ShoppingList) -> some View {
		Button(.listsOpen, systemImage: "arrow.right.circle") {
			viewModel.openListTapped(list)
		}

		renameListButton(list)

		Divider()

		// W menu z rolą `.destructive` – usunięcie i tak czeka na potwierdzenie w alercie.
		Button(.listsDelete, systemImage: "trash", role: .destructive) {
			viewModel.deleteListTapped(list)
		}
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
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp.preview))
}

#Preview("Empty") {
	ListsView(viewModel: ListsViewModel(listsDataService: ListsDataServiceImp.preview(lists: [])))
}
