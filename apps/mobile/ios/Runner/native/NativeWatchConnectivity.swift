import Flutter
import Foundation
import HealthKit
import WatchConnectivity

/// Reicht die WCSession-Rückrufe an den Main Actor weiter. Sie kommen auf einer
/// Hintergrund-Queue; Nachrichten werden dort dekodiert, damit nur Werttypen wechseln.
private final class WatchSessionBridge: NSObject, WCSessionDelegate {
  weak var owner: NativeWatchConnectivity?

  private func onMain(_ body: @escaping @MainActor (NativeWatchConnectivity) -> Void) {
    Task { @MainActor [weak self] in
      if let owner = self?.owner { body(owner) }
    }
  }

  func session(
    _: WCSession,
    activationDidCompleteWith _: WCSessionActivationState,
    error _: Error?
  ) {
    onMain { $0.sessionStateChanged() }
  }

  func sessionDidBecomeInactive(_: WCSession) {
    // Nichts zu tun: Erst `sessionDidDeactivate` aktiviert die Sitzung neu.
  }

  func sessionDidDeactivate(_ session: WCSession) {
    // Nach einem Uhrenwechsel neu aktivieren, damit die neue Uhr erreichbar wird.
    session.activate()
  }

  func sessionWatchStateDidChange(_: WCSession) {
    onMain { $0.sessionStateChanged() }
  }

  func sessionReachabilityDidChange(_: WCSession) {
    onMain { $0.sessionStateChanged() }
  }

  func session(_: WCSession, didReceiveMessage message: [String: Any]) {
    guard let decoded = GainerWatchWire.decode(GainerWatchMessage.self, from: message) else { return }
    onMain { $0.receive(decoded) }
  }

  func session(
    _: WCSession,
    didReceiveMessage message: [String: Any],
    replyHandler: @escaping ([String: Any]) -> Void
  ) {
    replyHandler([:])
    guard let decoded = GainerWatchWire.decode(GainerWatchMessage.self, from: message) else { return }
    onMain { $0.receive(decoded) }
  }
}

/// Verbindung zur Gainer-Watch-App: Verfügbarkeit, Start der Watch-App mit einer
/// Workout-Sitzung, Zustand an die Uhr, Puls und Befehle von der Uhr.
/// Puls geht direkt an den Pulsmonitor; Befehle wartet in einer kurzen Schlange, bis
/// Dart sie abholt, weil die App für sie auch im Hintergrund geweckt werden kann.
@MainActor
final class NativeWatchConnectivity {
  static let shared = NativeWatchConnectivity()

  /// Befehle verfallen, wenn Dart sie so lange nicht abholt.
  nonisolated static let commandLifetimeSeconds: TimeInterval = 120
  nonisolated static let maxPendingCommands = 10

  private struct PendingCommand {
    let command: PlatformWatchCommand
    let receivedAt: Date
  }

  private let bridge = WatchSessionBridge()
  private lazy var healthStore = HKHealthStore()
  private weak var monitor: NativeHeartRateMonitor?
  private var flutterApi: MobileWatchFlutterApiProtocol?
  private var pending: [PendingCommand] = []
  private var state = GainerWatchState.idle
  private var activated = false

  init() {
    bridge.owner = self
  }

  // MARK: - Anmeldung

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    flutterApi = MobileWatchFlutterApi(binaryMessenger: binaryMessenger)
    activate()
  }

  func attach(monitor: NativeHeartRateMonitor) {
    self.monitor = monitor
    activate()
  }

  private func activate() {
    guard !activated, WCSession.isSupported() else { return }
    activated = true
    let session = WCSession.default
    session.delegate = bridge
    session.activate()
  }

  private var session: WCSession? {
    guard WCSession.isSupported() else { return nil }
    let session = WCSession.default
    return session.activationState == .activated ? session : nil
  }

  // MARK: - Pigeon-Operationen

  func availability() -> PlatformWatchAvailability {
    guard let session else {
      return PlatformWatchAvailability(
        supported: WCSession.isSupported(), paired: false, appInstalled: false, reachable: false)
    }
    return PlatformWatchAvailability(
      supported: true,
      paired: session.isPaired,
      appInstalled: session.isPaired && session.isWatchAppInstalled,
      reachable: session.isReachable
    )
  }

  /// Startet die Watch-App mit einer Workout-Sitzung; false ohne bereite Uhr.
  func startWorkout(kind: String, activityType: String?) async -> Bool {
    guard let session, session.isPaired, session.isWatchAppInstalled,
      HKHealthStore.isHealthDataAvailable(),
      let configuration = Self.workoutConfiguration(kind: kind, activityType: activityType)
    else { return false }
    do {
      try await healthStore.startWatchApp(toHandle: configuration)
      sendState()
      return true
    } catch {
      return false
    }
  }

  func update(state platformState: PlatformWatchState) throws {
    guard let next = Self.watchState(from: platformState) else {
      throw PigeonError(code: "invalid_watch_state", message: "The watch state is incomplete.", details: nil)
    }
    let changed = next != state
    state = next
    if changed { sendState() }
  }

  func takeCommands(now: Date = Date()) -> [PlatformWatchCommand] {
    let fresh = pending.filter { now.timeIntervalSince($0.receivedAt) <= Self.commandLifetimeSeconds }
    pending.removeAll()
    return fresh.map(\.command)
  }

  // MARK: - Rückrufe

  fileprivate func sessionStateChanged() {
    sendState()
  }

  fileprivate func receive(_ message: GainerWatchMessage) {
    if let heartRate = message.validHeartRate {
      monitor?.receiveWatchHeartRate(bpm: heartRate.bpm, at: heartRate.at)
      return
    }
    guard message.schemaVersion == GainerWatchWire.schemaVersion,
      let command = message.command,
      let sessionId = message.sessionId, Self.isPlausibleId(sessionId),
      message.setId.map(Self.isPlausibleId) ?? true
    else { return }
    pending.append(
      PendingCommand(
        command: PlatformWatchCommand(type: command.rawValue, sessionId: sessionId, setId: message.setId),
        receivedAt: Date()
      ))
    if pending.count > Self.maxPendingCommands {
      pending.removeFirst(pending.count - Self.maxPendingCommands)
    }
    let flutterApi = flutterApi
    Task { try? await flutterApi?.watchCommandsAvailable() }
  }

  // MARK: - Senden

  /// Zustand als Application Context (kommt auch später an) und, wenn die Uhr
  /// erreichbar ist, zusätzlich sofort als Nachricht.
  private func sendState() {
    guard let session, session.isPaired, session.isWatchAppInstalled,
      let payload = GainerWatchWire.encode(state)
    else { return }
    try? session.updateApplicationContext(payload)
    if session.isReachable {
      session.sendMessage(
        payload, replyHandler: nil,
        errorHandler: { _ in
          // Der Application Context oben stellt den Zustand trotzdem zu.
        })
    }
  }

  // MARK: - Hilfen

  nonisolated static func isPlausibleId(_ id: String) -> Bool {
    !id.isEmpty && id.count <= 128
  }

  /// Workout-Konfiguration der Uhr; immer `indoor`, damit die Uhr kein GPS nutzt.
  nonisolated static func workoutConfiguration(kind: String, activityType: String?)
    -> HKWorkoutConfiguration?
  {
    let configuration = HKWorkoutConfiguration()
    configuration.locationType = .indoor
    switch kind {
    case "cardio":
      configuration.activityType = cardioActivityType(activityType)
    case "strength":
      configuration.activityType = .traditionalStrengthTraining
    case "measurement":
      configuration.activityType = .mindAndBody
    default:
      return nil
    }
    return configuration
  }

  nonisolated static func cardioActivityType(_ activityType: String?) -> HKWorkoutActivityType {
    switch activityType {
    case "IndoorCycling": return .cycling
    case "Running": return .running
    case "Walking": return .walking
    case "Rowing": return .rowing
    case "Elliptical": return .elliptical
    case "SkiErgometer": return .crossCountrySkiing
    case "StairStepper": return .stairClimbing
    default: return .other
    }
  }

  nonisolated static func watchState(from state: PlatformWatchState) -> GainerWatchState? {
    guard let kind = GainerWatchKind(rawValue: state.kind) else { return nil }
    let result = GainerWatchState(
      kind: kind,
      sessionId: kind == .idle ? nil : state.sessionId,
      title: state.title,
      startedAtMs: state.startedAtUtcEpochMilliseconds,
      zones: (state.zones ?? []).map {
        GainerWatchZone(
          number: Int(clamping: $0.number),
          lowerBpm: Int(clamping: $0.lowerBpm),
          upperBpm: Int(clamping: $0.upperBpm))
      },
      exerciseName: state.exerciseName,
      setLabel: state.setLabel,
      targetText: state.targetText,
      setId: state.setId,
      canCompleteSet: state.canCompleteSet && state.setId != nil,
      restEndsAtMs: state.restEndsAtUtcEpochMilliseconds,
      restRemainingSeconds: state.restRemainingSeconds.map { Int(clamping: $0) }
    )
    return result.isValid ? result : nil
  }
}
