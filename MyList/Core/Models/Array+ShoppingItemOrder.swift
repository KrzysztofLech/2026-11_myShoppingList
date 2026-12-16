import Foundation

/// Kolejność pozycji listy wynikająca z `sortOrder` – wspólna dla serwisu danych i ekranu detali.

nonisolated extension Array where Element == ShoppingItem {

	/// Pozycje w kolejności wyświetlania: według `sortOrder`, przy równych wartościach według daty utworzenia.
	func sortedForDisplay() -> [ShoppingItem] {
		sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
	}

	/// `sortOrder` dla pozycji dopisywanej na koniec: o 1 większy od największego, 0 dla pustej listy.
	var nextSortOrder: Double {
		(map(\.sortOrder).max() ?? -1) + 1
	}

	/// Nowe wartości `sortOrder` po przeniesieniu pozycji `ids` przed pozycję `beforeID` albo – gdy jest `nil`
	/// lub nie ma jej w tablicy – na koniec. Przenoszone pozycje dostają wartości równo rozłożone między
	/// nowymi sąsiadami i zachowują swoją wzajemną kolejność; pozostałe pozycje się nie zmieniają.
	/// Gdy między sąsiadami nie ma miejsca (równe wartości, wyczerpana precyzja `Double`), wszystkie pozycje
	/// są numerowane od nowa. Gdy `beforeID` wskazuje jedną z przenoszonych pozycji, trafiają one przed
	/// pierwszą nieprzenoszoną pozycję za nią. Nieznane identyfikatory są pomijane.
	/// - Returns: nowe `sortOrder` według identyfikatora pozycji; tylko pozycje, które trzeba zmienić.
	func sortOrdersAfterMoving(_ ids: [UUID], before beforeID: UUID?) -> [UUID: Double] {
		let ordered = sortedForDisplay()
		let moving = Set(ids)
		let moved = ordered.filter { moving.contains($0.id) }

		guard !moved.isEmpty else { return [:] }

		let remaining = ordered.filter { !moving.contains($0.id) }

		// Pozycja docelowa – pierwsza nieprzenoszona od `beforeID`; jej brak oznacza koniec listy.
		let targetID = beforeID.flatMap { beforeID in
			ordered.firstIndex { $0.id == beforeID }.flatMap { index in
				ordered[index...].first { !moving.contains($0.id) }?.id
			}
		}
		let targetIndex = targetID.flatMap { targetID in remaining.firstIndex { $0.id == targetID } }
			?? remaining.endIndex
		let lower = targetIndex > remaining.startIndex ? remaining[targetIndex - 1].sortOrder : nil
		let upper = targetIndex < remaining.endIndex ? remaining[targetIndex].sortOrder : nil

		guard let sortOrders = Self.sortOrders(count: moved.count, between: lower, and: upper) else {
			var reordered = remaining
			reordered.insert(contentsOf: moved, at: targetIndex)
			return Dictionary(uniqueKeysWithValues: reordered.enumerated().map { ($1.id, Double($0)) })
		}

		return Dictionary(uniqueKeysWithValues: zip(moved.map(\.id), sortOrders))
	}

	/// Rosnące wartości `sortOrder` dla `count` pozycji wstawianych między sąsiadów `lower` i `upper`
	/// (`nil` – brak sąsiada z tej strony); `nil`, gdy wartości nie mieszczą się ściśle między sąsiadami.
	private static func sortOrders(count: Int, between lower: Double?, and upper: Double?) -> [Double]? {
		let steps = (1...count).map(Double.init)
		let sortOrders: [Double] =
			switch (lower, upper) {
			case (let lower?, let upper?): steps.map { lower + (upper - lower) * $0 / Double(count + 1) }
			case (let lower?, nil): steps.map { lower + $0 }
			case (nil, let upper?): steps.map { upper - Double(count + 1) + $0 }
			case (nil, nil): steps
			}

		let bounded = [lower].compactMap { $0 } + sortOrders + [upper].compactMap { $0 }

		guard zip(bounded, bounded.dropFirst()).allSatisfy({ $0 < $1 }) else { return nil }

		return sortOrders
	}

}
