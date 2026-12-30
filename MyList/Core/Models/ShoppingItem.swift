import Foundation

/// Pozycja na liście lub pod-liście zakupów.

nonisolated struct ShoppingItem: Identifiable, Hashable, Sendable {

	let id: UUID
	var name: String
	var note: String?			// Notatka do pozycji.
	var number: Double?			// Ilość.
	var isImportant: Bool		// Pozycja oznaczona jako ważna.
	var sortOrder: Double

	let createdAt: Date
	var updatedAt: Date
	var createdBy: String?		// Identyfikator użytkownika iCloud, który dodał pozycję.

	var isChecked: Bool
	var checkedAt: Date?		// Kiedy odhaczono pozycję; `nil`, gdy nieodhaczona.
	var checkedBy: String?		// Identyfikator użytkownika iCloud, który odhaczył pozycję.

	init(
		id: UUID = UUID(),
		name: String,
		note: String? = nil,
		number: Double? = nil,
		isImportant: Bool = false,
		sortOrder: Double = 0,
		createdAt: Date,
		updatedAt: Date,
		createdBy: String? = nil,
		isChecked: Bool = false,
		checkedAt: Date? = nil,
		checkedBy: String? = nil
	) {
		self.id = id
		self.name = name
		self.note = note
		self.number = number
		self.isImportant = isImportant
		self.isChecked = isChecked
		self.sortOrder = sortOrder
		self.createdAt = createdAt
		self.updatedAt = updatedAt
		self.createdBy = createdBy
		self.checkedAt = checkedAt
		self.checkedBy = checkedBy
	}

}
