import CloudKit
import Foundation
import Synchronization
import Testing

@testable import MyList

struct StartupServiceImpTests {

	@Test func availableAccountIsReportedAsAvailable() async throws {
		let service = makeService(accountStatus: { .available })

		#expect(try await service.isICloudAccountAvailable())
	}

	@Test(arguments: [
		CKAccountStatus.noAccount, .restricted, .couldNotDetermine, .temporarilyUnavailable,
	])
	func otherAccountStatusesAreReportedAsUnavailable(status: CKAccountStatus) async throws {
		let service = makeService(accountStatus: { status })

		#expect(try await service.isICloudAccountAvailable() == false)
	}

	@Test func failedAccountStatusCheckThrowsStartupServiceError() async {
		let service = makeService(accountStatus: { throw CKError(.networkUnavailable) })

		await #expect(throws: StartupServiceError.self) {
			try await service.isICloudAccountAvailable()
		}
	}

	// MARK: - Dane

	@Test func loadDataWithInMemoryStoreSucceeds() async throws {
		let service = makeService(accountStatus: { .available })

		try await service.loadData(isCloudSyncEnabled: false)
	}

	@Test(arguments: [true, false])
	func loadDataPassesSyncDecisionToStore(isCloudSyncEnabled: Bool) async throws {
		let decisions = Mutex<[Bool]>([])
		let service = StartupServiceImp(
			loadStores: { isEnabled in decisions.withLock { $0.append(isEnabled) } },
			accountStatus: { .available }
		)

		try await service.loadData(isCloudSyncEnabled: isCloudSyncEnabled)

		#expect(decisions.withLock { $0 } == [isCloudSyncEnabled])
	}

	@Test(arguments: [true, false])
	func resetDataPassesSyncDecisionToStore(isCloudSyncEnabled: Bool) async throws {
		let decisions = Mutex<[Bool]>([])
		let service = StartupServiceImp(
			loadStores: { _ in },
			resetStores: { isEnabled in decisions.withLock { $0.append(isEnabled) } },
			accountStatus: { .available }
		)

		try await service.resetData(isCloudSyncEnabled: isCloudSyncEnabled)

		#expect(decisions.withLock { $0 } == [isCloudSyncEnabled])
	}

	@Test func failedStoreLoadThrowsDataLoadFailed() async {
		let service = StartupServiceImp(
			loadStores: { _ in throw CocoaError(.fileReadCorruptFile) },
			accountStatus: { .available }
		)

		await #expect {
			try await service.loadData(isCloudSyncEnabled: false)
		} throws: { error in
			guard case StartupServiceError.dataLoadFailed = error else { return false }

			return true
		}
	}

	@Test func failedStoreResetThrowsDataResetFailed() async {
		let service = StartupServiceImp(
			loadStores: { _ in },
			resetStores: { _ in throw CocoaError(.fileWriteNoPermission) },
			accountStatus: { .available }
		)

		await #expect {
			try await service.resetData(isCloudSyncEnabled: false)
		} throws: { error in
			guard case StartupServiceError.dataResetFailed = error else { return false }

			return true
		}
	}

	// MARK: - Pierwsze pobranie z iCloud

	@Test func waitForInitialSyncWaitsWithThreeSecondLimit() async {
		let timeouts = Mutex<[Duration]>([])
		let service = StartupServiceImp(
			loadStores: { _ in },
			accountStatus: { .available },
			waitForInitialImport: { timeout in
				timeouts.withLock { $0.append(timeout) }
				return false
			}
		)

		await service.waitForInitialSync()

		#expect(timeouts.withLock { $0 } == [.seconds(3)])
	}

	// MARK: - Pomocnicze

	/// Serwis startu na nowym magazynie w pamięci z podanym statusem konta iCloud.
	private func makeService(
		accountStatus: @escaping @Sendable () async throws -> CKAccountStatus
	) -> StartupServiceImp {
		StartupServiceImp(persistence: PersistenceController(inMemory: true), accountStatus: accountStatus)
	}

}
