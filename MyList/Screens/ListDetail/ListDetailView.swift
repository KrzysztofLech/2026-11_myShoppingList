import SwiftUI

/// Ekran detali

struct ListDetailView: View {

	@State private var viewModel: ListDetailViewModel
	@FocusState private var isNewItemFieldFocused: Bool
	@Environment(\.dismiss) private var dismiss

	/// Czy klawiatura jest wysunięta – wtedy edytowaną pozycję można przewinąć nad nią od razu.
	@State private var isKeyboardVisible = false

	init(viewModel: ListDetailViewModel) {
		self.viewModel = viewModel
	}

	var body: some View {
		itemsContent
			// Śliwkowa poświata, ta sama co na ekranie list – także przy pustej liście i ładowaniu.
			.background { GlowBackground() }
			.navigationTitle(navigationTitle)
			.navigationBarTitleDisplayMode(.inline)
			.task {
				await viewModel.loadList()
			}
			// Zmiany z iCloud odświeżają listę na bieżąco; lista usunięta na innym urządzeniu zamyka ekran.
			.task {
				await viewModel.observeRemoteChanges()
			}
			.onChange(of: viewModel.isListDeleted) { _, isListDeleted in
				if isListDeleted {
					dismiss()
				}
			}
			.toolbar {
				sublistToolbarItems
			}

			// Dotknięcie obszaru pozycji (także pustego) chowa klawiaturę.
			// Gest równoczesny, więc nie blokuje dotknięć wierszy listy.
			.contentShape(.rect)
			.simultaneousGesture(
				TapGesture().onEnded {
					isNewItemFieldFocused = false
				}
			)

			.safeAreaBar(edge: .top) {
				// Pasek nad listą, przypięty pod paskiem nawigacji – widoczny niezależnie od przewinięcia listy.
				// Pasek bezpiecznego obszaru (zamiast zwykłej wstawki) przedłuża pod sobą rozmyty efekt krawędzi
				// przewijania z paska nawigacji, więc przewijane pozycje rozmywają się także pod sublistami.
				sublistsBar
			}

			.safeAreaBar(edge: .bottom) {
				// Pole nowej pozycji przypięte do dołu ekranu; przy otwartej klawiaturze podjeżdża nad nią.
				// Pasek bezpiecznego obszaru przedłuża pod polem rozmyty efekt krawędzi przewijania.
				newItemBar
			}
			// Wyraźne rozmyte tło pod paskami (nawigacji z sublistami i polem nowej pozycji) zamiast ledwo
			// widocznego, domyślnego wygaszania przewijanych pozycji.
			.scrollEdgeEffectStyle(.hard, for: [.top, .bottom])
			// Ekran ustępuje klawiaturze tylko przy wpisywaniu pozycji. Klawiatura alertu (np. nazwa sublisty)
			// nie podnosi nieaktywnego pola nowej pozycji.
			.ignoresSafeArea(isNewItemFieldFocused ? [] : .keyboard, edges: .bottom)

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

	// MARK: - Tytuł

	/// Nazwa listy z liczbą nieodhaczonych i wszystkich pozycji (wybranej sublisty albo całej listy).
	/// Bez pozycji – sama nazwa; pusty, dopóki lista nie zostanie pobrana.
	private var navigationTitle: Text {
		guard viewModel.showsItemsCount else { return Text(verbatim: viewModel.title) }

		return Text(.listDetailTitle(viewModel.title, viewModel.uncheckedItemsCount, viewModel.totalItemsCount))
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
		// Systemowy wskaźnik pobierania, dopóki lista nie przyjdzie z serwisu.
		if viewModel.isLoading && viewModel.list == nil {
			ProgressView()
				.frame(maxWidth: .infinity, maxHeight: .infinity)
		} else if viewModel.items.isEmpty {
			EmptyListPlaceholder()
		} else {
			ScrollViewReader { proxy in
				List {
					ForEach(viewModel.items) { item in
						itemRow(item)
					}
					// Pozycję można chwycić i przeciągnąć w inne miejsce listy – gdy jest więcej niż jedna.
					.reorderable(isEnabled: viewModel.canReorderItems)
				}
				.reorderContainer(for: ShoppingItem.self) { difference in
					moveItems(difference)
				}
				// Systemowe tło listy ukryte, żeby było widać śliwkowe tło ekranu.
				.scrollContentBackground(.hidden)
				// Mniejszy górny margines listy – pierwsza pozycja bliżej paska sublist.
				.contentMargins(.vertical, 8, for: .scrollContent)
				// Przewinięcie listy palcem chowa klawiaturę – poza edycją pozycji. Klawiatura wysuwa się,
				// gdy palec wciąż trzyma pozycję; przy pozycjach z dołu listy wysuwa się pod nim, a najmniejszy
				// ruch palca chowałby ją interaktywnie i przerywał edycję.
				.scrollDismissesKeyboard(viewModel.isEditingItem ? .never : .interactively)
				
				// Nowa pozycja przewinięta na dół widocznego obszaru – tuż nad polem i klawiaturą.
				.onChange(of: viewModel.lastAddedItemID) { _, itemID in
					guard let itemID else { return }

					withAnimation {
						proxy.scrollTo(itemID, anchor: .bottom)
					}
				}

				// Edytowana pozycja przewinięta tuż nad pole edycji i klawiaturę. Gdy klawiatura dopiero się
				// wysuwa, przewinięcie czeka na koniec jej animacji – wcześniej lista nie zna jeszcze wysokości
				// klawiatury i pozycja zostałaby pod nią.
				.onChange(of: viewModel.editingItemID) {
					guard isKeyboardVisible else { return }

					scrollToEditedItem(with: proxy)
				}
				.task {
					let notifications = NotificationCenter.default.notifications(
						named: UIResponder.keyboardDidShowNotification
					)
					for await _ in notifications {
						isKeyboardVisible = true
						scrollToEditedItem(with: proxy)
					}
				}
				.task {
					let notifications = NotificationCenter.default.notifications(
						named: UIResponder.keyboardWillHideNotification
					)
					for await _ in notifications {
						isKeyboardVisible = false
					}
				}
			}
		}
	}

	/// Przewija listę tak, żeby edytowana pozycja była na dole widocznego obszaru – tuż nad polem edycji.
	private func scrollToEditedItem(with proxy: ScrollViewProxy) {
		guard let itemID = viewModel.editingItemID else { return }

		withAnimation {
			proxy.scrollTo(itemID, anchor: .bottom)
		}
	}

	// MARK: - Zmiana kolejności pozycji

	/// Przekazuje upuszczenie przeciąganych pozycji do ViewModelu: przed którą pozycję trafiają (`nil` – na koniec).
	private func moveItems(_ difference: ReorderDifference<UUID, ReorderableSingleCollectionIdentifier>) {
		let beforeItemID: UUID? =
			switch difference.destination.position {
			case .before(let itemID): itemID
			case .end: nil
			}
		Task {
			await viewModel.itemsMoved(difference.sources, before: beforeItemID)
		}
	}

	// MARK: - Wiersz pozycji listy

	/// Dwukrotne dotknięcie wiersza włącza edycję pozycji w polu na dole ekranu; edytowany wiersz jest podświetlony.
	private func itemRow(_ item: ShoppingItem) -> some View {
		ShoppingItemLabel(name: item.name, isChecked: item.isChecked)
			.contentShape(.rect)	// Dotknięcie działa na całej szerokości wiersza, nie tylko na tekście.
			.onTapGesture(count: 2) {	// Przytrzymanie zostaje dla przeciągania pozycji.
				editItem(item)
			}
			.accessibilityAction(named: Text(.listDetailEditItem)) {
				editItem(item)
			}
			.listRowBackground(viewModel.isEditing(item) ? Color.accentColor.opacity(0.2) : nil)
			// Przesunięcie w prawo odhacza pozycję albo cofa odhaczenie; pełne przesunięcie od razu wykonuje akcję.
			.swipeActions(edge: .leading, allowsFullSwipe: true) {
				checkItemButton(item)
			}
			// Przesunięcie w lewo usuwa pozycję; pełne przesunięcie od razu wykonuje akcję.
			.swipeActions(edge: .trailing, allowsFullSwipe: true) {
				deleteItemButton(item)
			}
	}

	// MARK: - Przycisk odhaczania pozycji

	/// Odhaczona pozycja dostaje przycisk cofnięcia odhaczenia, nieodhaczona – przycisk odhaczenia.
	private func checkItemButton(_ item: ShoppingItem) -> some View {
		Button(
			item.isChecked ? .listDetailUncheckItem : .listDetailCheckItem,
			systemImage: item.isChecked ? "arrow.uturn.backward" : "checkmark"
		) {
			Task {
				await viewModel.itemSwipedRight(item)
			}
		}
		.tint(item.isChecked ? .gray : .green)
	}

	private func editItem(_ item: ShoppingItem) {
		withAnimation {
			viewModel.itemDoubleTapped(item)
		}
		isNewItemFieldFocused = true
	}

	// MARK: - Przycisk usuwania pozycji

	private func deleteItemButton(_ item: ShoppingItem) -> some View {
		Button(.listDetailDeleteItem, systemImage: "trash", role: .destructive) {
			Task {
				await viewModel.itemSwipedLeft(item)
			}
		}
	}

	// MARK: - Pasek sublist

	private var sublistsBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			sublistButtons
				.padding(.horizontal, 16)
		}
		.scrollClipDisabled()
		.safeAreaInset(edge: .trailing, spacing: 0) {
			addSublistButton
		}
		.padding(.bottom, 8)
	}

	/// Przyciski sublist; przy więcej niż jednej subliście można je przeciągać. Przy jednej pasek nie jest
	/// kontenerem `reorderContainer` – sam kontener (bez `reorderable()` i mimo `isEnabled: false`) pozwala
	/// chwycić przycisk.
	@ViewBuilder
	private var sublistButtons: some View {
		let buttons = HStack(spacing: nil) {
			ForEach(viewModel.sublists) { sublist in
				sublistButton(sublist)
			}
			.reorderable(isEnabled: viewModel.canReorderSublists)
		}
		if viewModel.canReorderSublists {
			buttons
				.reorderContainer(for: ShoppingList.self) { difference in
					moveSublists(difference)
				}
		} else {
			buttons
		}
	}

	// MARK: - Zmiana kolejności sublist

	/// Przekazuje upuszczenie przeciąganych sublist do ViewModelu: przed którą sublistę trafiają
	/// (`nil` – na koniec). `Task.immediate` ustawia nową kolejność jeszcze w trakcie upuszczenia (do pierwszego
	/// `await`), jak na ekranie list – zwykły `Task` na moment cofałby przesuwany przycisk na stare miejsce.
	private func moveSublists(_ difference: ReorderDifference<UUID, ReorderableSingleCollectionIdentifier>) {
		let beforeSublistID: UUID? =
			switch difference.destination.position {
			case .before(let sublistID): sublistID
			case .end: nil
			}
		Task.immediate {
			await viewModel.sublistsMoved(difference.sources, before: beforeSublistID)
		}
	}

	// MARK: - Przycisk dodawania sublisty

	private var addSublistButton: some View {
		CircleAddButton(title: .listDetailAddSublist) {
			viewModel.addSublistTapped()
		}
		.padding(.trailing, 16)
	}

	// MARK: - Pole nowej pozycji

	private var newItemBar: some View {
		HStack(spacing: 8) {
			newItemField
			submitItemButton
		}
		// Bez klawiatury pole schodzi bliżej dolnej krawędzi ekranu (ujemny odstęp). Przy wysuniętej klawiaturze
		// dolna granica bezpiecznego obszaru to jej górna krawędź, więc ujemny odstęp wsuwałby pole pod klawiaturę.
		.padding(EdgeInsets(top: 8, leading: 16, bottom: isNewItemFieldFocused ? 8 : -8, trailing: 16))
	}

	/// W trybie edycji „+” zamienia się w przycisk zapisu.
	private var submitItemButton: some View {
		Group {
			if viewModel.isEditingItem {
				CircleAddButton(title: .listDetailSaveItem, systemImage: "checkmark") {
					submitItem()
				}
			} else {
				CircleAddButton(title: .listDetailAddItem) {
					submitItem()
				}
			}
		}
		.disabled(!viewModel.canSubmitItem)
	}

	/// Podpowiedź w pustym polu wskazuje, gdzie trafi pozycja: do wybranej sublisty albo listy głównej.
	/// Pole pionowe (`axis: .vertical`), bo zwykłe pole po Return na chwilę oddaje fokus: klawiatura znika
	/// i przewinięcie do nowej pozycji liczy się bez niej. Pole pionowe zamiast tego wstawia znak nowej
	/// linii – jest on usuwany i traktowany jak zatwierdzenie, a klawiatura zostaje na miejscu.
	private var newItemField: some View {
		TextField(text: $viewModel.newItemName, axis: .vertical) {
			if viewModel.isEditingItem {
				Text(.listDetailEditItemPlaceholder)
			} else {
				Text(.listDetailNewItemPlaceholder(viewModel.newItemTargetName))
			}
		}
		.lineLimit(1...3)
		.focused($isNewItemFieldFocused)
		.onChange(of: viewModel.newItemName) { _, name in
			guard name.contains(where: \.isNewline) else { return }

			viewModel.newItemName = name.filter { !$0.isNewline }
			submitItem()
		}
		// Schowanie klawiatury (dotknięcie listy, przewinięcie, Return przy pustym polu) czyści pole.
		.onChange(of: isNewItemFieldFocused) { _, isFocused in
			guard !isFocused else { return }

			// Animacja razem z chowaniem klawiatury – pole płynnie zmniejsza się do jednej linii.
			withAnimation {
				viewModel.newItemFieldDismissed()
			}
		}
		.padding(.horizontal, 20)
		.padding(.vertical, 14)
		.glassEffect(.regular.interactive(), in: .capsule)
	}

	/// Dodaje pozycję i zostawia klawiaturę otwartą, żeby od razu wpisać następną. Zapis edytowanej
	/// pozycji kończy edycję i chowa klawiaturę. Przy pustym polu (Return bez tekstu) chowa klawiaturę.
	private func submitItem() {
		guard viewModel.canSubmitItem else {
			isNewItemFieldFocused = false
			return
		}

		guard viewModel.isEditingItem else {
			Task {
				await viewModel.addItem()
			}
			isNewItemFieldFocused = true
			return
		}

		Task {
			await viewModel.saveEditedItem()
			// Przy błędzie zapisu edycja trwa, więc klawiatura zostaje z wpisanym tekstem.
			guard !viewModel.isEditingItem else { return }

			isNewItemFieldFocused = false
		}
	}

	// MARK: - Przycisk sublisty

	private func sublistButton(_ sublist: ShoppingList) -> some View {
		Button(sublist.name) {
			viewModel.sublistTapped(sublist)
		}
		// Wybrana sublista wyróżniona szkłem w kolorze akcentu.
		.buttonStyle(.glass(viewModel.isSelected(sublist) ? .regular.tint(.accentColor) : .regular))
		.controlSize(.large)
		// Podgląd przeciąganej sublisty w kształcie kapsuły, jak sam przycisk – domyślnie system rysuje
		// zaokrąglony prostokąt.
		.contentShape(.dragPreview, .capsule)
	}

}

#Preview {
	NavigationStack {
		ListDetailView(
			viewModel: ListDetailViewModel(
				listID: ShoppingList.samples[0].id,
				listsDataService: ListsDataServiceImp.preview
			)
		)
	}
}

#Preview("Empty") {
	NavigationStack {
		ListDetailView(
			viewModel: ListDetailViewModel(
				listID: ShoppingList.samples[2].id,
				listsDataService: ListsDataServiceImp.preview
			)
		)
	}
}
