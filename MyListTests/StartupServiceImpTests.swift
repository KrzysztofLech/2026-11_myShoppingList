import CloudKit
import Testing

@testable import MyList

struct StartupServiceImpTests {

	@Test func availableAccountIsReportedAsAvailable() async throws {
		let service = StartupServiceImp(accountStatus: { .available })

		#expect(try await service.isICloudAccountAvailable())
	}

	@Test(arguments: [
		CKAccountStatus.noAccount, .restricted, .couldNotDetermine, .temporarilyUnavailable,
	])
	func otherAccountStatusesAreReportedAsUnavailable(status: CKAccountStatus) async throws {
		let service = StartupServiceImp(accountStatus: { status })

		#expect(try await service.isICloudAccountAvailable() == false)
	}

	@Test func failedAccountStatusCheckThrowsStartupServiceError() async {
		let service = StartupServiceImp(accountStatus: { throw CKError(.networkUnavailable) })

		await #expect(throws: StartupServiceError.self) {
			try await service.isICloudAccountAvailable()
		}
	}

}
