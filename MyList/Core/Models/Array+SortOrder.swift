import Foundation

/// Kolejność list głównych, sublist i pozycji wynikająca z `sortOrder` – wspólna dla serwisu danych i ekranów.

nonisolated extension Array where Element: SortOrdered {

	/// Elementy w kolejności wyświetlania: według `sortOrder`, przy równych wartościach według daty utworzenia.
	func sortedForDisplay() -> [Element] {
		sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
	}

	/// `sortOrder` dla elementu dopisywanego na koniec: o 1 większy od największego, 0 dla pustej listy.
	var nextSortOrder: Double {
		(map(\.sortOrder).max() ?? -1) + 1
	}

	/// Nowe wartości `sortOrder` po przeniesieniu elementów `ids` przed element `beforeID` albo – gdy jest `nil`
	/// lub nie ma go w tablicy – na koniec. Przenoszone elementy dostają wartości równo rozłożone między
	/// nowymi sąsiadami i zachowują swoją wzajemną kolejność; pozostałe elementy się nie zmieniają.
	/// Gdy między sąsiadami nie ma miejsca (równe wartości, wyczerpana precyzja `Double`), wszystkie elementy
	/// są numerowane od nowa. Gdy `beforeID` wskazuje jeden z przenoszonych elementów, trafiają one przed
	/// pierwszy nieprzenoszony element za nim. Nieznane identyfikatory są pomijane.
	/// - Returns: nowe `sortOrder` według identyfikatora elementu; tylko elementy, które trzeba zmienić.
	func sortOrdersAfterMoving(_ ids: [UUID], before beforeID: UUID?) -> [UUID: Double] {
		let ordered = sortedForDisplay()
		let moving = Set(ids)
		let moved = ordered.filter { moving.contains($0.id) }

		guard !moved.isEmpty else { return [:] }

		let remaining = ordered.filter { !moving.contains($0.id) }

		// Element docelowy – pierwszy nieprzenoszony od `beforeID`; jego brak oznacza koniec.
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

	/// Rosnące wartości `sortOrder` dla `count` elementów wstawianych między sąsiadów `lower` i `upper`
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
