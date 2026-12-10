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

	static let samples: [ShoppingList] = [
		ShoppingList(
			name: "Zakupy",
			createdAt: sampleDate(minutes: 0),
			items: [
				sampleItem(name: "Chleb", sortOrder: 0, minutes: 4),
				sampleItem(name: "Mleko", sortOrder: 1, minutes: 5, isChecked: true),
				sampleItem(name: "Jajka", sortOrder: 2, minutes: 6)
			],
			sublists: [
				ShoppingList(
					name: "Lidl",
					createdAt: sampleDate(minutes: 3),
					items: [
						sampleItem(name: "Masło z Lidla", sortOrder: 0, minutes: 7),
						sampleItem(name: "Ser żółty z Lidla", sortOrder: 1, minutes: 8),
						sampleItem(name: "Pomidory z Lidla", sortOrder: 2, minutes: 9),
						sampleItem(name: "Kefir z Lidla", sortOrder: 3, minutes: 10)
					]
				),
				ShoppingList(
					name: "Dino",
					createdAt: sampleDate(minutes: 12),
					items: [
						sampleItem(name: "Kiełbasa z Dino", sortOrder: 0, minutes: 13),
						sampleItem(name: "Ziemniaki z Dino", sortOrder: 1, minutes: 14)
					]
				)
			]
		),
		ShoppingList(
			name: "Apteka",
			createdAt: sampleDate(minutes: 1),
			items: [
				sampleItem(name: "Witamina C", sortOrder: 0, minutes: 10),
				sampleItem(name: "Plastry", sortOrder: 1, minutes: 11)
			]
		),
		ShoppingList(
			name: "Castorama",
			createdAt: sampleDate(minutes: 2)
		)
	]

	private static func sampleItem(
		name: String,
		sortOrder: Double,
		minutes: Double,
		isChecked: Bool = false
	) -> ShoppingItem {
		let date = sampleDate(minutes: minutes)
		return ShoppingItem(
			name: name,
			sortOrder: sortOrder,
			createdAt: date,
			updatedAt: date,
			isChecked: isChecked,
			checkedAt: isChecked ? date : nil
		)
	}

	private static func sampleDate(minutes: Double) -> Date {
		Date(timeIntervalSince1970: 1_780_000_000 + minutes * 60)
	}

}
