import CoreData
import Synchronization

/// Stos Core Data aplikacji: kontener z magazynem list, sublist i pozycji (na dysku albo w pamięci).
/// Kontener jest gotowy na CloudKit, ale synchronizacja pozostaje wyłączona do etapu iCloud.

nonisolated final class PersistenceController: Sendable {

	/// Autor zmian zapisywany w historii zmian; pozwoli odróżnić zmiany aplikacji od zmian z iCloud.
	private static let transactionAuthor = "app"

	private let container: NSPersistentCloudKitContainer

	/// - Parameter inMemory: `true` – magazyn tylko w pamięci (testy, podglądy), dane znikają po zamknięciu.
	init(inMemory: Bool = false) {
		container = NSPersistentCloudKitContainer(name: "MyList", managedObjectModel: Self.model)

		guard let description = container.persistentStoreDescriptions.first else {
			AppLogger.error("Persistence: missing store description")
			return
		}

		if inMemory {
			description.url = URL(filePath: "/dev/null")
		}
		description.cloudKitContainerOptions = nil	// Synchronizacja wyłączona do etapu iCloud.
		description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
		description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
	}

	/// Model wczytany raz dla wszystkich kontenerów – kilka kopii tego samego modelu (np. w testach)
	/// powoduje ostrzeżenia Core Data o wielu encjach dla jednej klasy. `nonisolated(unsafe)`, bo
	/// `NSManagedObjectModel` nie jest `Sendable`, a model po wczytaniu nie jest już zmieniany.
	nonisolated(unsafe) private static let model: NSManagedObjectModel = {
		let bundle = Bundle(for: ShoppingListEntity.self)
		guard
			let url = bundle.url(forResource: "MyList", withExtension: "momd"),
			let model = NSManagedObjectModel(contentsOf: url)
		else {
			AppLogger.error("Persistence: data model 'MyList.momd' not found in \(bundle.bundlePath)")
			return NSManagedObjectModel()
		}

		return model
	}()

	// MARK: - Ładowanie

	/// Synchronicznie ładuje magazyn danych; rzuca `PersistenceError.storeLoadFailed`, gdy się nie uda.
	func loadStores() throws {
		let loadError = Mutex<(any Error)?>(nil)
		container.loadPersistentStores { description, error in
			guard let error else { return }

			AppLogger.error("Persistence: loading store \(description.url?.path() ?? "-") failed: \(error)")
			loadError.withLock { $0 = error }
		}

		if let error = loadError.withLock({ $0 }) {
			throw PersistenceError.storeLoadFailed(error)
		}

		container.viewContext.automaticallyMergesChangesFromParent = true
		AppLogger.success("Persistence: store loaded")
	}

	// MARK: - Konteksty

	/// Nowy kontekst w tle do zapisu zmian; przy konflikcie wygrywają zmiany z tego kontekstu.
	func newBackgroundContext() -> NSManagedObjectContext {
		let context = container.newBackgroundContext()
		context.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
		context.transactionAuthor = Self.transactionAuthor
		return context
	}

	// MARK: - Wstawianie list

	/// Wstawia listy z sublistami i pozycjami (z ich identyfikatorami i datami) i zapisuje je;
	/// do testów i podglądów. Rzuca `PersistenceError.saveFailed`, gdy zapis się nie uda.
	func insert(_ lists: [ShoppingList]) throws {
		let context = newBackgroundContext()
		try context.performAndWait {
			for list in lists {
				let entity = Self.insert(list, parent: nil, into: context)
				for sublist in list.sublists {
					Self.insert(sublist, parent: entity, into: context)
				}
			}

			do {
				try context.save()
			} catch {
				AppLogger.error("Persistence: saving inserted lists failed: \(error)")
				throw PersistenceError.saveFailed(error)
			}
		}
	}

	/// Encja listy z pozycjami (bez sublist) podpięta do listy `parent`; `nil` – lista główna.
	@discardableResult
	private static func insert(
		_ list: ShoppingList,
		parent: ShoppingListEntity?,
		into context: NSManagedObjectContext
	) -> ShoppingListEntity {
		let entity = ShoppingListEntity(context: context)
		entity.id = list.id
		entity.name = list.name
		entity.createdAt = list.createdAt
		entity.sortOrder = list.sortOrder
		entity.parent = parent

		for item in list.items {
			let itemEntity = ShoppingItemEntity(context: context)
			itemEntity.id = item.id
			itemEntity.name = item.name
			itemEntity.sortOrder = item.sortOrder
			itemEntity.createdAt = item.createdAt
			itemEntity.updatedAt = item.updatedAt
			itemEntity.createdBy = item.createdBy
			itemEntity.isChecked = item.isChecked
			itemEntity.checkedAt = item.checkedAt
			itemEntity.checkedBy = item.checkedBy
			itemEntity.list = entity
		}

		return entity
	}

}
