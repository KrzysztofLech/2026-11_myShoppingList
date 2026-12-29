import CoreData
import Foundation
import Testing

@testable import MyList

struct DuplicateRemoverTests {

	@Test func duplicatedListsLeaveOneCopyOfEveryListSublistAndItem() throws {
		let persistence = try makePersistence()
		try persistence.insert(ShoppingList.samples)
		try persistence.insert(ShoppingList.samples)

		let removedCount = try removeDuplicates(in: persistence)

		#expect(removedCount == objectCount(in: ShoppingList.samples))
		#expect(try mainLists(in: persistence) == ShoppingList.samples)
	}

	@Test func itemsOfRemovedCopyAreMovedToKeptList() throws {
		let persistence = try makePersistence()
		let list = ShoppingList(name: "Zakupy", createdAt: Date(), items: [makeItem("Mleko")])
		var copy = list
		copy.items = [makeItem("Chleb")]
		try persistence.insert([list])
		try persistence.insert([copy])

		try removeDuplicates(in: persistence)

		let lists = try mainLists(in: persistence)
		#expect(lists.count == 1)
		#expect(Set(lists.first?.items.map(\.name) ?? []) == ["Mleko", "Chleb"])
	}

	@Test func copyWithSmallestRecordNameIsKept() throws {
		let persistence = try makeDuplicatedList(names: "Pierwsza", "Druga")

		try removeDuplicates(in: persistence) { object in
			(object as? ShoppingListEntity)?.name == "Pierwsza" ? "B" : "A"
		}

		#expect(try mainLists(in: persistence).map(\.name) == ["Druga"])
	}

	@Test func copyNotSentToICloudLosesToSentCopy() throws {
		let persistence = try makeDuplicatedList(names: "Pierwsza", "Druga")

		try removeDuplicates(in: persistence) { object in
			(object as? ShoppingListEntity)?.name == "Pierwsza" ? "Z" : nil
		}

		#expect(try mainLists(in: persistence).map(\.name) == ["Pierwsza"])
	}

	@Test func withoutDuplicatesNothingIsRemoved() throws {
		let persistence = try makePersistence()
		try persistence.insert(ShoppingList.samples)

		let removedCount = try removeDuplicates(in: persistence)

		#expect(removedCount == 0)
		#expect(try mainLists(in: persistence) == ShoppingList.samples)
	}

	// MARK: - Pomocnicze

	/// Nowy kontroler w pamięci z załadowanym magazynem.
	private func makePersistence() throws -> PersistenceController {
		let persistence = PersistenceController(inMemory: true)
		try persistence.loadStores()
		return persistence
	}

	/// Kontroler z dwoma egzemplarzami tej samej listy (to samo `id`) o różnych nazwach.
	private func makeDuplicatedList(names first: String, _ second: String) throws -> PersistenceController {
		let persistence = try makePersistence()
		let list = ShoppingList(name: first, createdAt: Date())
		var copy = list
		copy.name = second
		try persistence.insert([list])
		try persistence.insert([copy])
		return persistence
	}

	private func makeItem(_ name: String) -> ShoppingItem {
		ShoppingItem(name: name, createdAt: Date(), updatedAt: Date())
	}

	/// Usuwa duplikaty i zapisuje zmiany; `recordName` – nazwa rekordu CloudKit obiektu (`nil` – niewysłany).
	@discardableResult
	private func removeDuplicates(
		in persistence: PersistenceController,
		recordName: @escaping @Sendable (NSManagedObject) -> String? = { _ in nil }
	) throws -> Int {
		let context = persistence.newBackgroundContext()
		return try context.performAndWait {
			let removedCount = try DuplicateRemover.removeDuplicates(in: context) { objectID in
				recordName(context.object(with: objectID))
			}
			if context.hasChanges {
				try context.save()
			}
			return removedCount
		}
	}

	/// Listy główne z magazynu w kolejności wyświetlania.
	private func mainLists(in persistence: PersistenceController) throws -> [ShoppingList] {
		let context = persistence.newBackgroundContext()
		return try context.performAndWait {
			let request = ShoppingListEntity.fetchRequest()
			request.predicate = NSPredicate(format: "parent == nil")
			return try context.fetch(request).compactMap { $0.toModel() }.sortedForDisplay()
		}
	}

	/// Liczba list, sublist i pozycji w `lists`.
	private func objectCount(in lists: [ShoppingList]) -> Int {
		lists.reduce(0) { count, list in
			count + 1 + list.items.count + objectCount(in: list.sublists)
		}
	}

}
