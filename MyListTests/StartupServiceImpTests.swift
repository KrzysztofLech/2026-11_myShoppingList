import CloudKit
import Foundation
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

		try await service.loadData()
	}

	@Test func failedStoreLoadThrowsDataLoadFailed() async {
		let service = StartupServiceImp(
			loadStores: { throw CocoaError(.fileReadCorruptFile) },
			accountStatus: { .available }
		)

		await #expect {
			try await service.loadData()
		} throws: { error in
			guard case StartupServiceError.dataLoadFailed = error else { return false }

			return true
		}
	}

	@Test func failedStoreResetThrowsDataResetFailed() async {
		let service = StartupServiceImp(
			loadStores: {},
			resetStores: { throw CocoaError(.fileWriteNoPermission) },
			accountStatus: { .available }
		)

		await #expect {
			try await service.resetData()
		} throws: { error in
			guard case StartupServiceError.dataResetFailed = error else { return false }

			return true
		}
	}

	// MARK: - Pomocnicze

	/// Serwis startu na nowym magazynie w pamięci z podanym statusem konta iCloud.
	private func makeService(
		accountStatus: @escaping @Sendable () async throws -> CKAccountStatus
	) -> StartupServiceImp {
		StartupServiceImp(persistence: PersistenceController(inMemory: true), accountStatus: accountStatus)
	}

}
