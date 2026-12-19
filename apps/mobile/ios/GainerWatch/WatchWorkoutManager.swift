import Foundation
import HealthKit

/// Laufende Summen der Sitzung, wie `statistics(for:)` sie liefert.
private struct WatchMetricTotals {
  var energyKcal: Double?
  var distanceMeters: Double?
  var at: Date
}

/// Workout-Sitzung der Uhr für Live-Puls, aktive Energie und Distanz. Das Workout wird am Ende
/// verworfen (`discardWorkout`), damit Apple Health kein zweites Workout neben dem der iPhone-App
/// bekommt. Die Sitzung wird aufs iPhone gespiegelt: Darüber kommen Puls, Messwerte und Befehle
/// auch bei ausgeschaltetem Display an. Ohne Spiegelung bleibt WatchConnectivity der Weg.
///
/// Energie und Distanz (#831) gehen als laufende Summen je iPhone-Einheit ans iPhone, höchstens
/// alle `metricsIntervalSeconds`, mit jedem Befehl und einmal beim Ende; das iPhone zählt.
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

  /// iPhone-Einheit, auf die sich die gesendeten Summen beziehen, und ihre Art.
  private var metricsSessionId: String?
  private var metricsKind: GainerWatchKind = .idle
  /// Summen der Sitzung beim Wechsel zu `metricsSessionId`: Eine weitere Einheit in derselben
  /// Uhrsitzung beginnt so bei 0. Die erste Einheit einer Sitzung beginnt immer bei 0.
  private var metricsBaseline: WatchMetricTotals?
  private var latestTotals: WatchMetricTotals?
  private var lastMetricsSentAt: Date?

  /// Höchstens so oft geht ein Stand von Energie und Distanz ans iPhone.
  nonisolated static let metricsIntervalSeconds: TimeInterval = 5

  nonisolated private static let bpmUnit = HKUnit.count().unitDivided(by: .minute())

  /// Typen, deren Summen die Uhr ans iPhone sendet.
  nonisolated private static var metricTypes: Set<HKSampleType> {
    [
      HKQuantityType(.activeEnergyBurned),
      HKQuantityType(.distanceWalkingRunning),
      HKQuantityType(.distanceCycling),
    ]
  }

  /// Startet die Sitzung mit der Konfiguration vom iPhone; eine laufende bleibt bestehen, ebenso
  /// eine eigene Aufzeichnung der Uhr (#845): watchOS führt nur eine Workout-Sitzung.
  func start(_ configuration: HKWorkoutConfiguration) {
    guard session == nil, !WatchOutdoorRecorder.shared.isRecording else { return }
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

  /// Beendet die Sitzung und verwirft das Workout. Der letzte Stand geht vorher ans iPhone.
  func finish() {
    if let metrics = metrics(forSession: metricsSessionId, kind: metricsKind) {
      WatchPhoneLink.shared.send(.metrics(metrics))
    }
    session?.end()
    builder?.discardWorkout()
    reset()
  }

  private func begin(_ configuration: HKWorkoutConfiguration) {
    guard session == nil, !WatchOutdoorRecorder.shared.isRecording,
      HKHealthStore.isHealthDataAvailable()
    else { return }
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
    // Eine neue Sitzung zählt ab 0 für die Einheit, die das iPhone gerade meldet.
    let state = WatchPhoneLink.shared.state
    metricsSessionId = state.sessionId
    metricsKind = state.kind
    metricsBaseline = nil
    latestTotals = nil
    lastMetricsSentAt = nil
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
    metricsSessionId = nil
    metricsKind = .idle
    metricsBaseline = nil
    latestTotals = nil
    lastMetricsSentAt = nil
  }

  // MARK: - Energie und Distanz

  /// Das iPhone meldet eine Einheit: Wechselt sie innerhalb der Sitzung, gehören die Summen bis
  /// hier zur vorigen Einheit. `idle` beendet die Sitzung (`finish`) mit dem Stand der letzten.
  func phoneStateChanged(_ state: GainerWatchState) {
    guard isRunning, state.kind != .idle else { return }
    if state.sessionId != metricsSessionId {
      metricsBaseline = metricsSessionId == nil ? nil : latestTotals
      metricsSessionId = state.sessionId
      lastMetricsSentAt = nil
    }
    metricsKind = state.kind
  }

  /// Aktueller Stand für die laufende Einheit, für Befehle; nil ohne Cardio-Einheit oder Training
  /// oder ohne Summen.
  func currentMetrics() -> GainerWatchMetrics? {
    metrics(forSession: metricsSessionId, kind: metricsKind)
  }

  private func metrics(forSession sessionId: String?, kind: GainerWatchKind) -> GainerWatchMetrics? {
    guard isRunning, let sessionId, kind == .cardio || kind == .strength, let totals = latestTotals
    else { return nil }
    let baseline = metricsBaseline
    return GainerWatchMetrics(
      sessionId: sessionId,
      activeEnergyKcal: Self.since(baseline?.energyKcal, totals.energyKcal),
      distanceMeters: Self.since(baseline?.distanceMeters, totals.distanceMeters),
      at: totals.at)
  }

  /// Summe seit dem Basisstand; nie negativ.
  nonisolated private static func since(_ baseline: Double?, _ total: Double?) -> Double? {
    total.map { max(0, $0 - (baseline ?? 0)) }
  }

  fileprivate func receive(_ totals: WatchMetricTotals, now: Date = Date()) {
    guard isRunning else { return }
    latestTotals = totals
    if let lastMetricsSentAt, now.timeIntervalSince(lastMetricsSentAt) < Self.metricsIntervalSeconds {
      return
    }
    guard let metrics = currentMetrics() else { return }
    lastMetricsSentAt = now
    WatchPhoneLink.shared.send(.metrics(metrics))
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

  /// Summen von aktiver Energie (kcal) und Distanz (m, Gehen/Laufen plus Rad); nil ohne beide.
  /// Der Zeitpunkt ist das Ende der jüngsten Statistik, nie in der Zukunft.
  nonisolated fileprivate static func metricTotals(
    from builder: HKLiveWorkoutBuilder, now: Date = Date()
  ) -> WatchMetricTotals? {
    let energy = builder.statistics(for: HKQuantityType(.activeEnergyBurned))
    let distances = [HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)]
      .compactMap { builder.statistics(for: $0) }
      .filter { $0.sumQuantity() != nil }
    let energyKcal = energy?.sumQuantity()?.doubleValue(for: .kilocalorie())
    let distanceMeters: Double? =
      distances.isEmpty
      ? nil
      : distances.reduce(0) { $0 + ($1.sumQuantity()?.doubleValue(for: .meter()) ?? 0) }
    guard energyKcal != nil || distanceMeters != nil else { return nil }
    let ends = ([energy].compactMap { $0 } + distances).map(\.endDate)
    let at = min(ends.max() ?? now, now)
    return WatchMetricTotals(energyKcal: energyKcal, distanceMeters: distanceMeters, at: at)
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
    let latest =
      collectedTypes.contains(HKQuantityType(.heartRate))
      ? Self.latestHeartRate(from: workoutBuilder) : nil
    let totals =
      collectedTypes.isDisjoint(with: Self.metricTypes)
      ? nil : Self.metricTotals(from: workoutBuilder)
    guard latest != nil || totals != nil else { return }
    Task { @MainActor in
      if let latest { self.receive(bpm: latest.bpm, at: latest.at) }
      if let totals { self.receive(totals) }
    }
  }

  nonisolated func workoutBuilderDidCollectEvent(_: HKLiveWorkoutBuilder) {
    // Die Sitzung der Uhr wird nie pausiert: Auch in einer Cardio-Pause liefert sie weiter
    // Puls und Summen, und ihr Workout wird ohnehin verworfen. Pausen führt allein das iPhone;
    // es zählt Zuwächse aus Pausen nicht.
  }
}
