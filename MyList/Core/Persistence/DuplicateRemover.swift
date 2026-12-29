import CoreData

/// Usuwa duplikaty list (także sublist) i pozycji – egzemplarze o tym samym `id`, które CloudKit może dostarczyć,
/// gdy kontener wyśle te same dane drugi raz (np. po ponownym zalogowaniu do iCloud). CloudKit nie obsługuje
/// ograniczeń unikalności, więc duplikaty trzeba usuwać po imporcie.
///
/// Każde urządzenie musi zostawić ten sam egzemplarz – inaczej jedno usunęłoby X, drugie Y i po synchronizacji
/// nie zostałby żaden. Dlatego zostaje egzemplarz o najmniejszej nazwie rekordu CloudKit (wspólnej dla urządzeń);
/// egzemplarze jeszcze niewysłane do iCloud (bez nazwy rekordu) przegrywają z wysłanymi.

nonisolated enum DuplicateRemover {

	/// Usuwa duplikaty w kontekście `context` (bez zapisu): pozycje i sublisty usuwanych list trafiają do
	/// zachowanej listy. Trzeba wywołać na kolejce kontekstu.
	/// - Parameter recordName: nazwa rekordu CloudKit obiektu; `nil` – obiekt jeszcze niewysłany do iCloud.
	/// - Returns: liczba usuniętych duplikatów.
	static func removeDuplicates(
		in context: NSManagedObjectContext,
		recordName: (NSManagedObjectID) -> String?
	) throws -> Int {
		var removedCount = 0

		// Listy główne i sublisty – pozycje i sublisty duplikatu przechodzą do zachowanej listy.
		let listGroups = try groups(of: ShoppingListEntity.fetchRequest(), in: context, by: \.id, recordName)
		for (keeper, duplicates) in listGroups {
			for duplicate in duplicates {
				for item in (duplicate.items as? Set<ShoppingItemEntity> ?? []) where !item.isDeleted {
					item.list = keeper
				}
				for sublist in (duplicate.sublists as? Set<ShoppingListEntity> ?? []) where !sublist.isDeleted {
					sublist.parent = keeper
				}
				context.delete(duplicate)
				removedCount += 1
			}
		}

		// Pozycje – także te przeniesione wyżej z usuniętych list.
		for (_, duplicates) in try groups(of: ShoppingItemEntity.fetchRequest(), in: context, by: \.id, recordName) {
			for duplicate in duplicates {
				context.delete(duplicate)
				removedCount += 1
			}
		}

		return removedCount
	}

	// MARK: - Pomocnicze

	/// Grupy obiektów o tym samym identyfikatorze (tylko te z co najmniej dwoma egzemplarzami): egzemplarz
	/// do zachowania i duplikaty do usunięcia.
	private static func groups<Entity: NSManagedObject>(
		of request: NSFetchRequest<Entity>,
		in context: NSManagedObjectContext,
		by id: KeyPath<Entity, UUID?>,
		_ recordName: (NSManagedObjectID) -> String?
	) throws -> [(keeper: Entity, duplicates: [Entity])] {
		let entities = try context.fetch(request).filter { !$0.isDeleted && $0[keyPath: id] != nil }

		return Dictionary(grouping: entities) { $0[keyPath: id] }
			.values
			.filter { $0.count > 1 }
			.compactMap { group in
				let ordered = group.sorted { isKept($0, before: $1, recordName) }
				guard let keeper = ordered.first else { return nil }

				return (keeper, Array(ordered.dropFirst()))
			}
	}

	/// Kolejność wyboru egzemplarza: najpierw wysłane do iCloud, według nazwy rekordu; niewysłane według adresu
	/// obiektu (są tylko na tym urządzeniu, więc wybór nie musi się zgadzać z innymi).
	private static func isKept(
		_ first: NSManagedObject,
		before second: NSManagedObject,
		_ recordName: (NSManagedObjectID) -> String?
	) -> Bool {
		switch (recordName(first.objectID), recordName(second.objectID)) {
		case (let firstName?, let secondName?):
			firstName < secondName
		case (.some, nil):
			true
		case (nil, .some):
			false
		case (nil, nil):
			first.objectID.uriRepresentation().absoluteString < second.objectID.uriRepresentation().absoluteString
		}
	}

}
