import Foundation

/// Lista zakupów z pozycjami i sublistami; sublista to ten sam typ zagnieżdżony w `sublists`.

nonisolated struct ShoppingList: Identifiable, Hashable, Sendable {

	let id: UUID
	var name: String
	var note: String?				// Notatka do listy.
	var icon: String?				// Ikona listy.

	let createdAt: Date				// Data utworzenia; przy równym `sortOrder` decyduje o kolejności.
	var sortOrder: Double			// Kolejność ręczna list głównych albo sublist w ramach listy głównej.

	var items: [ShoppingItem]
	var sublists: [ShoppingList]	// Tylko jeden poziom: sublista nie ma własnych sublist (pilnuje aplikacja).

	init(
		id: UUID = UUID(),
		name: String,
		note: String? = nil,
		icon: String? = nil,
		createdAt: Date,
		sortOrder: Double = 0,
		items: [ShoppingItem] = [],
		sublists: [ShoppingList] = []
	) {
		self.id = id
		self.name = name
		self.note = note
		self.icon = icon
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
						sampleItem(name: "Kefir z Lidla", sortOrder: 3, minutes: 10),
						sampleItem(name: "Jogurt naturalny z Lidla", sortOrder: 4, minutes: 11),
						sampleItem(name: "Ogórki z Lidla", sortOrder: 5, minutes: 12),
						sampleItem(name: "Banany z Lidla", sortOrder: 6, minutes: 13),
						sampleItem(name: "Jabłka z Lidla", sortOrder: 7, minutes: 14),
						sampleItem(name: "Makaron z Lidla", sortOrder: 8, minutes: 15),
						sampleItem(name: "Ryż z Lidla", sortOrder: 9, minutes: 16),
						sampleItem(name: "Kawa z Lidla", sortOrder: 10, minutes: 17),
						sampleItem(name: "Herbata z Lidla", sortOrder: 11, minutes: 18),
						sampleItem(name: "Sok pomarańczowy z Lidla", sortOrder: 12, minutes: 19),
						sampleItem(name: "Czekolada z Lidla", sortOrder: 13, minutes: 20)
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
