import CoreData

/// Lista główna albo sublista zapisana w Core Data; odpowiada strukturze `ShoppingList`.
/// Sublisty i pozycje są podpięte relacjami, bo udostępnienie (CKShare) listy głównej obejmuje
/// tylko obiekty z nią powiązane.

@objc(ShoppingListEntity)
nonisolated final class ShoppingListEntity: NSManagedObject {

	@NSManaged var id: UUID?
	@NSManaged var name: String
	@NSManaged var createdAt: Date?
	@NSManaged var sortOrder: Double

	@NSManaged var items: NSSet?				// `ShoppingItemEntity`
	@NSManaged var sublists: NSSet?				// `ShoppingListEntity`
	@NSManaged var parent: ShoppingListEntity?	// `nil` – lista główna.

	@nonobjc class func fetchRequest() -> NSFetchRequest<ShoppingListEntity> {
		NSFetchRequest<ShoppingListEntity>(entityName: "ShoppingListEntity")
	}

}

// MARK: - Model

nonisolated extension ShoppingListEntity {

	/// Struktura `ShoppingList` z pozycjami (w kolejności wyświetlania) i sublistami (według daty utworzenia);
	/// `nil`, gdy brakuje identyfikatora albo daty utworzenia. Encje bez kompletnych danych są pomijane.
	func toModel() -> ShoppingList? {
		toModel(includingSublists: parent == nil)
	}

	/// Sublisty są zamieniane tylko dla listy głównej – aplikacja obsługuje jeden poziom zagnieżdżenia.
	private func toModel(includingSublists: Bool) -> ShoppingList? {
		guard let id, let createdAt else {
			AppLogger.warning("Persistence: skipped list without id or createdAt (\(objectID))")
			return nil
		}

		let itemEntities = items as? Set<ShoppingItemEntity> ?? []
		let sublistEntities = includingSublists ? sublists as? Set<ShoppingListEntity> ?? [] : []

		return ShoppingList(
			id: id,
			name: name,
			createdAt: createdAt,
			sortOrder: sortOrder,
			items: itemEntities.compactMap { $0.toModel() }.sortedForDisplay(),
			sublists: sublistEntities.compactMap { $0.toModel(includingSublists: false) }.sorted {
				$0.createdAt < $1.createdAt
			}
		)
	}

}
