import CoreData
import Foundation
import Testing

@testable import MyList

struct ListsDataServiceImpTests {

	@Test func mainListsReturnSampleLists() async throws {
		let service = try makeListsDataService()

		let lists = try await service.mainLists()

		#expect(lists == ShoppingList.samples)
	}

	@Test func listReturnsListWithItemsAndSublists() async throws {
		let service = try makeListsDataService()

		let list = try await service.list(id: ShoppingList.samples[0].id)

		#expect(list == ShoppingList.samples[0])
	}

	@Test func listReturnsCurrentData() async throws {
		let service = try makeListsDataService()
		let listID = ShoppingList.samples[0].id

		let sublist = try await service.createSublist(name: "Biedronka", listID: listID)

		let list = try await service.list(id: listID)
		#expect(list.sublists.last == sublist)
	}

	@Test func gettingMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.list(id: missingID)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func createListAppendsListAtEnd() async throws {
		let service = try makeListsDataService()

		let created = try await service.createList(name: "Warzywniak")

		let lists = try await service.mainLists()
		#expect(created.name == "Warzywniak")
		#expect(lists == ShoppingList.samples + [created])
	}

	@Test func renameListChangesOnlyThatListName() async throws {
		let service = try makeListsDataService()

		try await service.renameList(id: ShoppingList.samples[0].id, name: "Warzywniak")

		let lists = try await service.mainLists()
		#expect(lists[0].name == "Warzywniak")
		#expect(lists[0].sublists == ShoppingList.samples[0].sublists)
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func renamingMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.renameList(id: missingID, name: "Warzywniak")
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func deleteListRemovesOnlyThatList() async throws {
		let service = try makeListsDataService()

		try await service.deleteList(id: ShoppingList.samples[0].id)

		let lists = try await service.mainLists()
		#expect(lists == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func deletingMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.deleteList(id: missingID)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func createSublistAppendsSublistAtEndOfThatList() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]

		let created = try await service.createSublist(name: "Biedronka", listID: parent.id)

		let lists = try await service.mainLists()
		#expect(created.name == "Biedronka")
		#expect(lists[0].sublists == parent.sublists + [created])
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func creatingSublistInMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.createSublist(name: "Biedronka", listID: missingID)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func renameSublistChangesOnlyThatSublistName() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]
		let sublist = parent.sublists[0]

		try await service.renameSublist(id: sublist.id, name: "Biedronka", listID: parent.id)

		let lists = try await service.mainLists()
		#expect(lists[0].sublists[0].name == "Biedronka")
		#expect(Array(lists[0].sublists.dropFirst()) == Array(parent.sublists.dropFirst()))
	}

	@Test func deleteSublistRemovesOnlyThatSublist() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]

		try await service.deleteSublist(id: parent.sublists[0].id, listID: parent.id)

		let lists = try await service.mainLists()
		#expect(lists[0].sublists == Array(parent.sublists.dropFirst()))
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func deletingMissingSublistThrowsSublistNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.deleteSublist(id: missingID, listID: ShoppingList.samples[0].id)
		} throws: { error in
			guard case ListsDataServiceError.sublistNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func renamingSublistInMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.renameSublist(id: UUID(), name: "Biedronka", listID: missingID)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func createItemAppendsItemToMainListOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]

		let created = try await service.createItem(name: "Ser", listID: list.id, sublistID: nil)

		let lists = try await service.mainLists()
		#expect(created.name == "Ser")
		#expect(!created.isChecked)
		#expect(lists[0].items == list.items + [created])
		#expect(lists[0].sublists == list.sublists)
		#expect(created.sortOrder > (list.items.map(\.sortOrder).max() ?? 0))
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func createItemAppendsItemToSublistOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let sublist = list.sublists[0]

		let created = try await service.createItem(name: "Ser", listID: list.id, sublistID: sublist.id)

		let lists = try await service.mainLists()
		#expect(lists[0].items == list.items)
		#expect(lists[0].sublists[0].items == sublist.items + [created])
		#expect(Array(lists[0].sublists.dropFirst()) == Array(list.sublists.dropFirst()))
	}

	@Test func creatingItemInMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.createItem(name: "Ser", listID: missingID, sublistID: nil)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func creatingItemInMissingSublistThrowsSublistNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.createItem(name: "Ser", listID: ShoppingList.samples[0].id, sublistID: missingID)
		} throws: { error in
			guard case ListsDataServiceError.sublistNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	// MARK: - Zmiana nazwy pozycji

	@Test func renameItemChangesMainListItemOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let item = list.items[0]

		let renamed = try await service.renameItem(id: item.id, name: "Ser", listID: list.id, sublistID: nil)

		let lists = try await service.mainLists()
		#expect(renamed.id == item.id)
		#expect(renamed.name == "Ser")
		#expect(renamed.updatedAt >= item.updatedAt)
		#expect(lists[0].items == [renamed] + Array(list.items.dropFirst()))
		#expect(lists[0].sublists == list.sublists)
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func renameItemChangesSublistItemOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let sublist = list.sublists[0]
		let item = sublist.items[0]

		let renamed = try await service.renameItem(id: item.id, name: "Ser", listID: list.id, sublistID: sublist.id)

		let lists = try await service.mainLists()
		#expect(lists[0].items == list.items)
		#expect(lists[0].sublists[0].items == [renamed] + Array(sublist.items.dropFirst()))
		#expect(Array(lists[0].sublists.dropFirst()) == Array(list.sublists.dropFirst()))
	}

	@Test func renamingMissingItemThrowsItemNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.renameItem(id: missingID, name: "Ser", listID: ShoppingList.samples[0].id, sublistID: nil)
		} throws: { error in
			guard case ListsDataServiceError.itemNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func renamingItemInMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.renameItem(id: UUID(), name: "Ser", listID: missingID, sublistID: nil)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}


	// MARK: - Odhaczanie pozycji

	@Test func setItemCheckedChecksMainListItemOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let item = try #require(list.items.first { !$0.isChecked })

		let checked = try await service.setItemChecked(true, id: item.id, listID: list.id, sublistID: nil)

		let lists = try await service.mainLists()
		#expect(checked.id == item.id)
		#expect(checked.isChecked)
		#expect(checked.checkedAt != nil)
		#expect(checked.updatedAt >= item.updatedAt)
		#expect(lists[0].items == list.items.map { $0.id == item.id ? checked : $0 })
		#expect(lists[0].sublists == list.sublists)
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func setItemUncheckedClearsCheckedDate() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let item = try #require(list.items.first { $0.isChecked })

		let unchecked = try await service.setItemChecked(false, id: item.id, listID: list.id, sublistID: nil)

		#expect(!unchecked.isChecked)
		#expect(unchecked.checkedAt == nil)
		#expect(unchecked.checkedBy == nil)
	}

	@Test func setItemCheckedChangesSublistItemOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let sublist = list.sublists[0]
		let item = sublist.items[0]

		let changed = try await service.setItemChecked(
			!item.isChecked,
			id: item.id,
			listID: list.id,
			sublistID: sublist.id
		)

		let lists = try await service.mainLists()
		#expect(lists[0].items == list.items)
		#expect(lists[0].sublists[0].items == [changed] + Array(sublist.items.dropFirst()))
		#expect(Array(lists[0].sublists.dropFirst()) == Array(list.sublists.dropFirst()))
	}

	@Test func checkingMissingItemThrowsItemNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.setItemChecked(true, id: missingID, listID: ShoppingList.samples[0].id, sublistID: nil)
		} throws: { error in
			guard case ListsDataServiceError.itemNotFound(let id) = error else { return false }

			return id == missingID
		}
	}


	// MARK: - Usuwanie pozycji

	@Test func deleteItemRemovesMainListItemOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]

		try await service.deleteItem(id: list.items[0].id, listID: list.id, sublistID: nil)

		let lists = try await service.mainLists()
		#expect(lists[0].items == Array(list.items.dropFirst()))
		#expect(lists[0].sublists == list.sublists)
		#expect(Array(lists.dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func deleteItemRemovesSublistItemOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let sublist = list.sublists[0]

		try await service.deleteItem(id: sublist.items[0].id, listID: list.id, sublistID: sublist.id)

		let lists = try await service.mainLists()
		#expect(lists[0].items == list.items)
		#expect(lists[0].sublists[0].items == Array(sublist.items.dropFirst()))
		#expect(Array(lists[0].sublists.dropFirst()) == Array(list.sublists.dropFirst()))
	}

	@Test func deletingMissingItemThrowsItemNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.deleteItem(id: missingID, listID: ShoppingList.samples[0].id, sublistID: nil)
		} throws: { error in
			guard case ListsDataServiceError.itemNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	@Test func deletingItemInMissingSublistThrowsSublistNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.deleteItem(id: UUID(), listID: ShoppingList.samples[0].id, sublistID: missingID)
		} throws: { error in
			guard case ListsDataServiceError.sublistNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	// MARK: - Zmiana kolejności list

	/// Przykładowe listy mają równe `sortOrder`, więc pierwsze przeniesienie numeruje wszystkie od nowa.
	@Test func moveListsReordersListsAndReturnsChangedOnes() async throws {
		let service = try makeListsDataService()
		let lists = ShoppingList.samples

		let changed = try await service.moveLists(ids: [lists[2].id], beforeListID: lists[1].id)

		let stored = try await service.mainLists()
		#expect(stored.map(\.id) == [lists[0].id, lists[2].id, lists[1].id])
		#expect(stored == changed)
	}

	@Test func moveListsChangesSortOrderOfMovedListOnlyWhenThereIsRoom() async throws {
		let service = try makeListsDataService()
		let lists = ShoppingList.samples
		_ = try await service.moveLists(ids: [lists[2].id], beforeListID: lists[1].id)

		let changed = try await service.moveLists(ids: [lists[1].id], beforeListID: lists[2].id)

		let stored = try await service.mainLists()
		#expect(changed.map(\.id) == [lists[1].id])
		#expect(stored.map(\.id) == [lists[0].id, lists[1].id, lists[2].id])
		#expect(stored[1] == changed[0])
	}

	@Test func moveListsWithoutTargetPutsListsLast() async throws {
		let service = try makeListsDataService()
		let lists = ShoppingList.samples

		_ = try await service.moveLists(ids: [lists[0].id, lists[1].id], beforeListID: nil)

		let stored = try await service.mainLists()
		#expect(stored.map(\.id) == [lists[2].id, lists[0].id, lists[1].id])
	}

	@Test func createListAfterMoveGetsLastSortOrder() async throws {
		let service = try makeListsDataService()
		let lists = ShoppingList.samples
		_ = try await service.moveLists(ids: [lists[0].id], beforeListID: nil)

		let created = try await service.createList(name: "Warzywniak")

		#expect(try await service.mainLists().last == created)
	}

	@Test func movingMissingListThrowsListNotFoundAndKeepsLists() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.moveLists(ids: [ShoppingList.samples[0].id, missingID], beforeListID: nil)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
		#expect(try await service.mainLists() == ShoppingList.samples)
	}

	@Test func movingSublistAsMainListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let sublistID = ShoppingList.samples[0].sublists[0].id

		await #expect {
			try await service.moveLists(ids: [sublistID], beforeListID: nil)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == sublistID
		}
	}

	// MARK: - Zmiana kolejności sublist

	@Test func moveSublistsReordersSublistsAndReturnsChangedOnes() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]
		let sublists = parent.sublists

		let changed = try await service.moveSublists(
			ids: [sublists[1].id],
			beforeSublistID: sublists[0].id,
			listID: parent.id
		)

		let stored = try await service.list(id: parent.id)
		#expect(stored.sublists.map(\.id) == [sublists[1].id, sublists[0].id])
		#expect(changed == [stored.sublists[0]])
		#expect(stored.items == parent.items)
		#expect(Array(try await service.mainLists().dropFirst()) == Array(ShoppingList.samples.dropFirst()))
	}

	@Test func moveSublistsChangesSortOrderOfMovedSublistOnlyWhenThereIsRoom() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]
		let sublists = parent.sublists
		_ = try await service.moveSublists(ids: [sublists[1].id], beforeSublistID: sublists[0].id, listID: parent.id)

		let changed = try await service.moveSublists(
			ids: [sublists[0].id],
			beforeSublistID: sublists[1].id,
			listID: parent.id
		)

		let stored = try await service.list(id: parent.id)
		#expect(changed.map(\.id) == [sublists[0].id])
		#expect(stored.sublists.map(\.id) == [sublists[0].id, sublists[1].id])
		#expect(stored.sublists[0] == changed[0])
	}

	@Test func moveSublistsWithoutTargetPutsSublistsLast() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]
		let sublists = parent.sublists

		_ = try await service.moveSublists(ids: [sublists[0].id], beforeSublistID: nil, listID: parent.id)

		let stored = try await service.list(id: parent.id)
		#expect(stored.sublists.map(\.id) == [sublists[1].id, sublists[0].id])
	}

	@Test func createSublistAfterMoveGetsLastSortOrder() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]
		_ = try await service.moveSublists(ids: [parent.sublists[0].id], beforeSublistID: nil, listID: parent.id)

		let created = try await service.createSublist(name: "Biedronka", listID: parent.id)

		#expect(try await service.list(id: parent.id).sublists.last == created)
	}

	@Test func movingMissingSublistThrowsSublistNotFoundAndKeepsSublists() async throws {
		let service = try makeListsDataService()
		let parent = ShoppingList.samples[0]
		let missingID = UUID()

		await #expect {
			try await service.moveSublists(
				ids: [parent.sublists[0].id, missingID],
				beforeSublistID: nil,
				listID: parent.id
			)
		} throws: { error in
			guard case ListsDataServiceError.sublistNotFound(let id) = error else { return false }

			return id == missingID
		}
		#expect(try await service.list(id: parent.id).sublists == parent.sublists)
	}

	@Test func movingSublistOfOtherListThrowsSublistNotFound() async throws {
		let service = try makeListsDataService()
		let otherList = try await service.createList(name: "Warzywniak")
		let sublistID = ShoppingList.samples[0].sublists[0].id

		await #expect {
			try await service.moveSublists(ids: [sublistID], beforeSublistID: nil, listID: otherList.id)
		} throws: { error in
			guard case ListsDataServiceError.sublistNotFound(let id) = error else { return false }

			return id == sublistID
		}
	}

	@Test func movingSublistsInMissingListThrowsListNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.moveSublists(
				ids: [ShoppingList.samples[0].sublists[0].id],
				beforeSublistID: nil,
				listID: missingID
			)
		} throws: { error in
			guard case ListsDataServiceError.listNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	// MARK: - Zmiana kolejności pozycji

	@Test func moveItemsChangesSortOrderOfMovedMainListItemOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let items = list.items

		let changed = try await service.moveItems(
			ids: [items[2].id],
			beforeItemID: items[1].id,
			listID: list.id,
			sublistID: nil
		)

		let lists = try await service.mainLists()
		#expect(changed.map(\.id) == [items[2].id])
		#expect(lists[0].items.sortedForDisplay().map(\.id) == [items[0].id, items[2].id, items[1].id])
		#expect(lists[0].items.sortedForDisplay() == [items[0], changed[0], items[1]])
		#expect(changed[0].updatedAt > items[2].updatedAt)
		#expect(lists[0].sublists == list.sublists)
	}

	@Test func moveItemsWithoutTargetPutsItemsLast() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let items = list.items

		_ = try await service.moveItems(
			ids: [items[0].id, items[1].id],
			beforeItemID: nil,
			listID: list.id,
			sublistID: nil
		)

		let lists = try await service.mainLists()
		#expect(lists[0].items.sortedForDisplay().map(\.id) == [items[2].id, items[0].id, items[1].id])
	}

	@Test func moveItemsReordersSublistItemsOnly() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let sublist = list.sublists[1]

		_ = try await service.moveItems(
			ids: [sublist.items[0].id],
			beforeItemID: nil,
			listID: list.id,
			sublistID: sublist.id
		)

		let lists = try await service.mainLists()
		#expect(lists[0].items == list.items)
		#expect(lists[0].sublists[1].items.sortedForDisplay().map(\.id) == [sublist.items[1].id, sublist.items[0].id])
		#expect(lists[0].sublists[0] == list.sublists[0])
	}

	@Test func createItemAfterMoveGetsLastSortOrder() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let items = list.items
		_ = try await service.moveItems(ids: [items[0].id], beforeItemID: nil, listID: list.id, sublistID: nil)

		let created = try await service.createItem(name: "Ser", listID: list.id, sublistID: nil)

		let lists = try await service.mainLists()
		#expect(lists[0].items.sortedForDisplay().last == created)
	}

	@Test func movingMissingItemThrowsItemNotFoundAndKeepsItems() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let missingID = UUID()

		await #expect {
			try await service.moveItems(
				ids: [list.items[0].id, missingID],
				beforeItemID: nil,
				listID: list.id,
				sublistID: nil
			)
		} throws: { error in
			guard case ListsDataServiceError.itemNotFound(let id) = error else { return false }

			return id == missingID
		}
		#expect(try await service.mainLists()[0].items == list.items)
	}

	@Test func movingItemInMissingSublistThrowsSublistNotFound() async throws {
		let service = try makeListsDataService()
		let missingID = UUID()

		await #expect {
			try await service.moveItems(
				ids: [UUID()],
				beforeItemID: nil,
				listID: ShoppingList.samples[0].id,
				sublistID: missingID
			)
		} throws: { error in
			guard case ListsDataServiceError.sublistNotFound(let id) = error else { return false }

			return id == missingID
		}
	}

	// MARK: - Zapis w magazynie

	@Test func changesAreVisibleToOtherServiceOnSameStore() async throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		let writer = ListsDataServiceImp(persistence: persistence)
		let reader = ListsDataServiceImp(persistence: persistence)

		let list = try await writer.createList(name: "Warzywniak")
		let sublist = try await writer.createSublist(name: "Bazar", listID: list.id)
		let item = try await writer.createItem(name: "Marchew", listID: list.id, sublistID: sublist.id)

		let lists = try await reader.mainLists()
		#expect(lists.map(\.id) == [list.id])
		#expect(lists[0].sublists.map(\.id) == [sublist.id])
		#expect(lists[0].sublists[0].items == [item])
	}

	@Test func deleteListRemovesItsSublistsAndItemsFromStore() async throws {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		try persistence.insert([ShoppingList.samples[0]])
		let service = ListsDataServiceImp(persistence: persistence)

		try await service.deleteList(id: ShoppingList.samples[0].id)

		let (listCount, itemCount) = try entityCounts(in: persistence)
		#expect(listCount == 0)
		#expect(itemCount == 0)
	}

	@Test func deleteSublistRemovesItsItemsAndKeepsMainListItems() async throws {
		let list = ShoppingList.samples[0]
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		try persistence.insert([list])
		let service = ListsDataServiceImp(persistence: persistence)

		try await service.deleteSublist(id: list.sublists[0].id, listID: list.id)

		let (listCount, itemCount) = try entityCounts(in: persistence)
		let stored = try await service.list(id: list.id)
		#expect(listCount == 2)	// Lista główna i druga sublista.
		#expect(itemCount == list.items.count + list.sublists[1].items.count)
		#expect(stored.items == list.items)
	}

	@Test func createItemInSublistKeepsMainListItems() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]

		let created = try await service.createItem(name: "Ser", listID: list.id, sublistID: list.sublists[0].id)

		let stored = try await service.list(id: list.id)
		#expect(stored.items == list.items)
		#expect(stored.sublists[0].items.last == created)
	}

	@Test func moveItemsSavesNewSortOrderInStore() async throws {
		let service = try makeListsDataService()
		let list = ShoppingList.samples[0]
		let items = list.items

		_ = try await service.moveItems(ids: [items[0].id], beforeItemID: nil, listID: list.id, sublistID: nil)

		let stored = try await service.list(id: list.id)
		#expect(stored.items.map(\.id) == [items[1].id, items[2].id, items[0].id])
	}

	/// Liczba encji list (z sublistami) i pozycji w magazynie.
	private func entityCounts(in persistence: PersistenceController) throws -> (lists: Int, items: Int) {
		let context = persistence.newBackgroundContext()
		return try context.performAndWait {
			(
				try context.count(for: ShoppingListEntity.fetchRequest()),
				try context.count(for: ShoppingItemEntity.fetchRequest())
			)
		}
	}

}
