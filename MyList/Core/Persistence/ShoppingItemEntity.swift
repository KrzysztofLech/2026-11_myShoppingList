import CoreData

/// Pozycja listy lub sublisty zapisana w Core Data; odpowiada strukturze `ShoppingItem`.

@objc(ShoppingItemEntity)
nonisolated final class ShoppingItemEntity: NSManagedObject {

	@NSManaged var id: UUID?
	@NSManaged var name: String
	@NSManaged var sortOrder: Double

	@NSManaged var createdAt: Date?
	@NSManaged var updatedAt: Date?
	@NSManaged var createdBy: String?

	@NSManaged var isChecked: Bool
	@NSManaged var checkedAt: Date?
	@NSManaged var checkedBy: String?

	@NSManaged var list: ShoppingListEntity?		// Lista albo sublista, do której należy pozycja.

	@nonobjc class func fetchRequest() -> NSFetchRequest<ShoppingItemEntity> {
		NSFetchRequest<ShoppingItemEntity>(entityName: "ShoppingItemEntity")
	}

}

// MARK: - Model

nonisolated extension ShoppingItemEntity {

	/// Struktura `ShoppingItem` z danymi encji; `nil`, gdy brakuje identyfikatora albo dat
	/// (pola opcjonalne ze względu na CloudKit, np. rekord jeszcze niepełny po synchronizacji).
	func toModel() -> ShoppingItem? {
		guard let id, let createdAt, let updatedAt else {
			AppLogger.warning("Persistence: skipped item without id or dates (\(objectID))")
			return nil
		}

		return ShoppingItem(
			id: id,
			name: name,
			sortOrder: sortOrder,
			createdAt: createdAt,
			updatedAt: updatedAt,
			createdBy: createdBy,
			isChecked: isChecked,
			checkedAt: checkedAt,
			checkedBy: checkedBy
		)
	}

}
