import Foundation

/// Element z ręczną kolejnością (`sortOrder`) – lista główna, sublista albo pozycja listy.

nonisolated protocol SortOrdered: Identifiable where ID == UUID {

	var sortOrder: Double { get set }
	var createdAt: Date { get }

}

nonisolated extension ShoppingList: SortOrdered {}

nonisolated extension ShoppingItem: SortOrdered {}
