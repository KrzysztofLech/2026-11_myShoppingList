import Testing

@testable import MyList

struct StartupServiceImpTests {

	@Test func defaultMinimumDurationIsOneSecond() {
		#expect(StartupServiceImp.defaultMinimumDuration == .seconds(1))
	}

	@Test func prepareWaitsAtLeastMinimumDuration() async throws {
		let minimumDuration: Duration = .milliseconds(50)
		let service = StartupServiceImp(minimumDuration: minimumDuration)
		let clock = ContinuousClock()

		let elapsed = try await clock.measure {
			try await service.prepare()
		}

		#expect(elapsed >= minimumDuration)
	}

	@Test func cancelledPrepareThrowsCancellationError() async {
		// Długi czas, żeby anulowanie na pewno nastąpiło przed jego upływem.
		let service = StartupServiceImp(minimumDuration: .seconds(60))
		let task = Task { try await service.prepare() }

		task.cancel()

		await #expect(throws: CancellationError.self) {
			try await task.value
		}
	}

}
