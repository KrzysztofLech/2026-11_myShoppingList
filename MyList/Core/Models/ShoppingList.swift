import Foundation

/// Lista zakupów z pozycjami i pod-listami; pod-lista to ten sam typ zagnieżdżony w `sublists`.

nonisolated struct ShoppingList: Identifiable, Hashable, Sendable {

	let id: UUID
	var name: String

	let createdAt: Date				// Data utworzenia; listy wyświetlane są według niej rosnąco.
	var sortOrder: Double			// Kolejność ręczna, na przyszłość; na razie nieużywana.

	var items: [ShoppingItem]
	var sublists: [ShoppingList]	// Tylko jeden poziom: pod-lista nie ma własnych pod-list (pilnuje aplikacja).

	init(
		id: UUID = UUID(),
		name: String,
		createdAt: Date,
		sortOrder: Double = 0,
		items: [ShoppingItem] = [],
		sublists: [ShoppingList] = []
	) {
		self.id = id
		self.name = name
		self.createdAt = createdAt
		self.sortOrder = sortOrder
		self.items = items
		self.sublists = sublists
	}

}

/// Przykładowe listy do podglądów i testów.

nonisolated extension ShoppingList {

	/// 3 listy główne, z rosnącymi datami utworzenia; lista „Zakupy” ma 1 pod-listę.
	static let samples: [ShoppingList] = [
		ShoppingList(
			name: "Zakupy",
			createdAt: sampleDate(minutes: 0),
			sublists: [
				ShoppingList(name: "Lidl", createdAt: sampleDate(minutes: 3))
			]
		),
		ShoppingList(
			name: "Apteka",
			createdAt: sampleDate(minutes: 1)
		),
		ShoppingList(
			name: "Budowlany",
			createdAt: sampleDate(minutes: 2)
		)
	]

	private static func sampleDate(minutes: Double) -> Date {
		Date(timeIntervalSince1970: 1_780_000_000 + minutes * 60)
	}

}
