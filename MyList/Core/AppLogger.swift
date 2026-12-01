import OSLog

/// Logger aplikacji oparty na OSLog; każdy wpis zaczyna się ikoną poziomu.
/// W wersji produkcyjnej (bez `DEBUG`) wszystkie metody są puste.

nonisolated enum AppLogger {

	#if DEBUG
		private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MyList", category: "App")
	#endif

	/// 🔍 Szczegóły przydatne przy debugowaniu.
	static func debug(_ message: String) {
		#if DEBUG
			logger.debug("🔍 \(message, privacy: .public)")
		#endif
	}

	/// ℹ️ Informacja o przebiegu działania aplikacji.
	static func info(_ message: String) {
		#if DEBUG
			logger.info("ℹ️ \(message, privacy: .public)")
		#endif
	}

	/// ✅ Udane zakończenie operacji.
	static func success(_ message: String) {
		#if DEBUG
			logger.notice("✅ \(message, privacy: .public)")
		#endif
	}

	/// ⚠️ Sytuacja nietypowa, ale niebędąca błędem.
	static func warning(_ message: String) {
		#if DEBUG
			logger.warning("⚠️ \(message, privacy: .public)")
		#endif
	}

	/// ❌ Błąd, wraz ze szczegółami technicznymi.
	static func error(_ message: String) {
		#if DEBUG
			logger.error("❌ \(message, privacy: .public)")
		#endif
	}

}
