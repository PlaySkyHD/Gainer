import Foundation

/// Pigeon-Operationen für die Apple Watch und die HRV aus Apple Health.
extension GainerMobilePlatform {
  func readWatchAvailability() async throws -> PlatformWatchAvailability {
    NativeWatchConnectivity.shared.availability()
  }

  func startWatchWorkout(kind: String, activityType: String?) async throws -> Bool {
    await NativeWatchConnectivity.shared.startWorkout(kind: kind, activityType: activityType)
  }

  func updateWatchState(state: PlatformWatchState) async throws {
    try NativeWatchConnectivity.shared.update(state: state)
  }

  func takeWatchCommands() async throws -> [PlatformWatchCommand] {
    NativeWatchConnectivity.shared.takeCommands()
  }

  func takeWatchRecordings() async throws -> [String] {
    NativeWatchConnectivity.shared.takeRecordings()
  }

  func confirmWatchRecording(id: String) async throws {
    NativeWatchConnectivity.shared.confirmRecording(id)
  }

  func readLatestHeartRateVariability(
    sinceUtcEpochMilliseconds: Int64
  ) async throws -> PlatformHeartRateVariability? {
    let since = Date(timeIntervalSince1970: TimeInterval(sinceUtcEpochMilliseconds) / 1000)
    return try await NativeHeartRateVariability().latest(since: since)
  }
}
