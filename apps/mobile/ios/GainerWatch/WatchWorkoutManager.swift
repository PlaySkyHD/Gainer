import Foundation
import HealthKit

/// Workout-Sitzung der Uhr nur für den Live-Puls. Das Workout wird am Ende verworfen
/// (`discardWorkout`), damit Apple Health kein zweites Workout neben dem der iPhone-App bekommt.
/// Die Sitzung wird aufs iPhone gespiegelt: Darüber kommen Puls und Befehle auch bei
/// ausgeschaltetem Display an. Ohne Spiegelung bleibt WatchConnectivity der Weg.
@MainActor
final class WatchWorkoutManager: NSObject, ObservableObject {
  static let shared = WatchWorkoutManager()

  @Published private(set) var heartRate: Int?
  @Published private(set) var heartRateAt: Date?
  @Published private(set) var isRunning = false
  @Published private(set) var startedAt: Date?
  /// True, solange die gespiegelte Sitzung zuletzt Daten zustellen konnte.
  @Published private(set) var isMirrored = false

  private let healthStore = HKHealthStore()
  private var session: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  /// Die Spiegelung wurde für die laufende Sitzung gestartet.
  private var mirroringStarted = false

  nonisolated private static let bpmUnit = HKUnit.count().unitDivided(by: .minute())

  /// Startet die Sitzung mit der Konfiguration vom iPhone; eine laufende bleibt bestehen.
  func start(_ configuration: HKWorkoutConfiguration) {
    guard session == nil else { return }
    Task {
      // Ohne Erlaubnis liefert die Sitzung keinen Puls. Die einzige Anfrage der Uhr; watchOS
      // zeigt das Blatt nur, solange ein Typ aus `GainerHealthTypes` noch nicht entschieden ist.
      try? await healthStore.requestAuthorization(
        toShare: GainerHealthTypes.watchShare, read: GainerHealthTypes.watchRead)
      begin(configuration)
    }
  }

  /// Übernimmt nach einem Absturz der Watch-App die noch laufende Sitzung.
  func recover() {
    healthStore.recoverActiveWorkoutSession { [weak self] session, _ in
      guard let session else { return }
      Task { @MainActor in
        self?.attach(session, startDate: session.startDate ?? Date())
        self?.startMirroring(session)
      }
    }
  }

  /// Beendet die Sitzung und verwirft das Workout.
  func finish() {
    session?.end()
    builder?.discardWorkout()
    reset()
  }

  private func begin(_ configuration: HKWorkoutConfiguration) {
    guard session == nil, HKHealthStore.isHealthDataAvailable() else { return }
    do {
      let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
      let start = Date()
      attach(session, startDate: start)
      session.startActivity(with: start)
      let builder = self.builder
      Task { try? await builder?.beginCollection(at: start) }
      startMirroring(session)
    } catch {
      reset()
    }
  }

  private func attach(_ session: HKWorkoutSession, startDate: Date) {
    let builder = session.associatedWorkoutBuilder()
    builder.dataSource = HKLiveWorkoutDataSource(
      healthStore: healthStore, workoutConfiguration: session.workoutConfiguration)
    session.delegate = self
    builder.delegate = self
    self.session = session
    self.builder = builder
    startedAt = startDate
    isRunning = true
  }

  /// Spiegelt die Sitzung aufs iPhone; scheitert das, bleibt WatchConnectivity.
  private func startMirroring(_ session: HKWorkoutSession) {
    let id = ObjectIdentifier(session)
    session.startMirroringToCompanionDevice { [weak self] success, _ in
      guard success else { return }
      Task { @MainActor in
        guard let self, let current = self.session, ObjectIdentifier(current) == id else { return }
        self.mirroringStarted = true
        self.setMirrored(true)
      }
    }
  }

  /// Sendet über die gespiegelte Sitzung; false ohne Spiegelung oder wenn das Senden scheitert.
  func sendToPhone(_ data: Data) async -> Bool {
    guard let session, mirroringStarted else { return false }
    let delivered = await withCheckedContinuation { continuation in
      session.sendToRemoteWorkoutSession(data: data) { success, _ in
        continuation.resume(returning: success)
      }
    }
    if session === self.session { setMirrored(delivered) }
    return delivered
  }

  private func setMirrored(_ mirrored: Bool) {
    guard isMirrored != mirrored else { return }
    isMirrored = mirrored
    WatchPhoneLink.shared.mirroringChanged(mirrored)
  }

  private func reset() {
    session = nil
    builder = nil
    mirroringStarted = false
    setMirrored(false)
    isRunning = false
    startedAt = nil
    heartRate = nil
    heartRateAt = nil
  }

  fileprivate func receive(bpm: Int, at date: Date) {
    guard isRunning else { return }
    heartRate = bpm
    heartRateAt = date
    WatchPhoneLink.shared.send(.heartRate(bpm, at: date))
  }

  fileprivate func mirroringDisconnected(_ disconnected: HKWorkoutSession) {
    guard disconnected === session else { return }
    // HealthKit verbindet selbst neu; der nächste erfolgreiche Versand meldet es zurück.
    setMirrored(false)
  }

  fileprivate func sessionFailed(_ failed: HKWorkoutSession) {
    guard failed === session else { return }
    builder?.discardWorkout()
    reset()
  }

  nonisolated fileprivate static func latestHeartRate(
    from builder: HKLiveWorkoutBuilder
  ) -> (bpm: Int, at: Date)? {
    guard let statistics = builder.statistics(for: HKQuantityType(.heartRate)),
      let quantity = statistics.mostRecentQuantity()
    else { return nil }
    let bpm = Int(quantity.doubleValue(for: bpmUnit).rounded())
    let at = statistics.mostRecentQuantityDateInterval()?.end ?? Date()
    return (bpm, at)
  }
}

extension WatchWorkoutManager: HKWorkoutSessionDelegate {
  nonisolated func workoutSession(
    _: HKWorkoutSession,
    didChangeTo _: HKWorkoutSessionState,
    from _: HKWorkoutSessionState,
    date _: Date
  ) {
    // Start und Ende steuert der Manager selbst; Zustandswechsel brauchen keine Reaktion.
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError _: Error) {
    Task { @MainActor in self.sessionFailed(workoutSession) }
  }

  nonisolated func workoutSession(
    _ workoutSession: HKWorkoutSession,
    didDisconnectFromRemoteDeviceWithError _: Error?
  ) {
    Task { @MainActor in self.mirroringDisconnected(workoutSession) }
  }
}

extension WatchWorkoutManager: HKLiveWorkoutBuilderDelegate {
  nonisolated func workoutBuilder(
    _ workoutBuilder: HKLiveWorkoutBuilder,
    didCollectDataOf collectedTypes: Set<HKSampleType>
  ) {
    guard collectedTypes.contains(HKQuantityType(.heartRate)),
      let latest = Self.latestHeartRate(from: workoutBuilder)
    else { return }
    Task { @MainActor in self.receive(bpm: latest.bpm, at: latest.at) }
  }

  nonisolated func workoutBuilderDidCollectEvent(_: HKLiveWorkoutBuilder) {
    // Die Sitzung der Uhr wird nie pausiert: Auch in einer Cardio-Pause liefert sie weiter
    // Puls, und ihr Workout wird ohnehin verworfen. Pausen führt allein das iPhone.
  }
}
