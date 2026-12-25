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

  /// Aufzeichnung der Uhr (#845). Die Datei muss hier synchron verschoben werden, sonst löscht
  /// das System sie nach der Rückkehr.
  func session(_: WCSession, didReceive file: WCSessionFile) {
    guard let id = file.metadata?[GainerWatchWire.recordingKey] as? String,
      WatchRecordingInbox.applicationSupport()?.accept(file.fileURL, id: id) == true
    else { return }
    onMain { $0.recordingsArrived() }
  }
}

/// Eingang für Aufzeichnungen der Uhr (#845) unter `Application Support/gainer-watch-inbox`.
/// Der Dateiname ist die ID als UUID in Kleinbuchstaben; andere IDs bekommen keine Datei, damit
/// kein Pfad aus der Eingabe entsteht. Eine Datei bleibt, bis Dart sie bestätigt.
struct WatchRecordingInbox {
  /// Größere Dateien liest Dart nicht (24 h Strecke bei 1 Hz liegen weit darunter).
  static let maxFileBytes = 20 * 1024 * 1024

  let directory: URL

  static func applicationSupport() -> WatchRecordingInbox? {
    guard
      let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        .first
    else { return nil }
    return WatchRecordingInbox(
      directory: base.appendingPathComponent("gainer-watch-inbox", isDirectory: true))
  }

  func fileURL(for id: String) -> URL? {
    guard let uuid = UUID(uuidString: id) else { return nil }
    return directory.appendingPathComponent(uuid.uuidString.lowercased() + ".json", isDirectory: false)
  }

  /// Verschiebt [source] in den Eingang und ersetzt eine frühere Zustellung derselben ID.
  @discardableResult
  func accept(_ source: URL, id: String) -> Bool {
    guard let target = fileURL(for: id) else { return false }
    let manager = FileManager.default
    do {
      try manager.createDirectory(at: directory, withIntermediateDirectories: true)
      if manager.fileExists(atPath: target.path) { try manager.removeItem(at: target) }
      try manager.moveItem(at: source, to: target)
      return true
    } catch {
      return false
    }
  }

  /// Inhalt aller Eingangsdateien als UTF-8-Text; zu große oder unlesbare Dateien fehlen.
  func pendingJSON() -> [String] {
    guard
      let urls = try? FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: nil)
    else { return [] }
    return urls.filter { $0.pathExtension == "json" }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
      .compactMap { url in
        guard let data = try? Data(contentsOf: url), data.count <= Self.maxFileBytes else {
          return nil
        }
        return String(data: data, encoding: .utf8)
      }
  }

  func remove(_ id: String) {
    guard let url = fileURL(for: id) else { return }
    try? FileManager.default.removeItem(at: url)
  }
}

/// Delegate der von der Uhr gespiegelten Workout-Sitzung. Rückrufe kommen auf einer
/// Hintergrund-Queue; Daten werden dort dekodiert, damit nur Werttypen wechseln.
/// `@unchecked Sendable`: Der einzige Zustand ist der schwache Owner, gesetzt einmal im `init`
/// von `NativeWatchConnectivity`, bevor der Start-Handler die Bridge weitergibt.
private final class MirroredWorkoutBridge: NSObject, HKWorkoutSessionDelegate, @unchecked Sendable {
  weak var owner: NativeWatchConnectivity?

  private func ended(_ session: HKWorkoutSession) {
    let id = ObjectIdentifier(session)
    Task { @MainActor [weak self] in self?.owner?.mirroredSessionEnded(id) }
  }

  func workoutSession(
    _ workoutSession: HKWorkoutSession,
    didChangeTo toState: HKWorkoutSessionState,
    from _: HKWorkoutSessionState,
    date _: Date
  ) {
    if toState == .ended { ended(workoutSession) }
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError _: Error) {
    ended(workoutSession)
  }

  func workoutSession(
    _ workoutSession: HKWorkoutSession,
    didDisconnectFromRemoteDeviceWithError _: Error?
  ) {
    // Die Sitzung ist danach ungültig; ein Reconnect kommt als neue Sitzung im Start-Handler.
    ended(workoutSession)
  }

  func workoutSession(_: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
    let messages = data.compactMap { GainerWatchWire.decodeData(GainerWatchMessage.self, from: $0) }
    guard !messages.isEmpty else { return }
    Task { @MainActor [weak self] in
      guard let owner = self?.owner else { return }
      messages.forEach { owner.receive($0) }
    }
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
  private let mirroredBridge = MirroredWorkoutBridge()
  /// Von der Uhr gespiegelte Workout-Sitzung; über sie kommen Puls und Befehle auch bei
  /// ausgeschaltetem Display der Uhr. Die starke Referenz hält die Sitzung und ihren
  /// Delegate am Leben, bis sie endet.
  private var mirroredSession: HKWorkoutSession?
  private lazy var healthStore = HKHealthStore()
  private weak var monitor: NativeHeartRateMonitor?
  private var flutterApi: MobileWatchFlutterApiProtocol?
  private var recordingFlutterApi: MobileWatchRecordingFlutterApiProtocol?
  private var pending: [PendingCommand] = []
  private var state = GainerWatchState.idle
  private var activated = false

  init() {
    bridge.owner = self
    mirroredBridge.owner = self
  }

  /// Nimmt gespiegelte Workout-Sitzungen der Uhr an. Beim App-Start aufrufen: Das System
  /// startet die App für eine gespiegelte Sitzung auch im Hintergrund.
  func observeMirroredWorkouts() {
    guard HKHealthStore.isHealthDataAvailable() else { return }
    let delegate = mirroredBridge
    healthStore.workoutSessionMirroringStartHandler = { session in
      // Sofort setzen, damit keine Daten vor dem Wechsel auf den Main Actor verloren gehen.
      session.delegate = delegate
      Task { @MainActor in NativeWatchConnectivity.shared.adoptMirrored(session) }
    }
  }

  /// Ein Reconnect liefert eine neue Sitzung; sie ersetzt die alte.
  private func adoptMirrored(_ session: HKWorkoutSession) {
    mirroredSession = session
  }

  fileprivate func mirroredSessionEnded(_ id: ObjectIdentifier) {
    guard let mirroredSession, ObjectIdentifier(mirroredSession) == id else { return }
    self.mirroredSession = nil
  }

  // MARK: - Anmeldung

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    flutterApi = MobileWatchFlutterApi(binaryMessenger: binaryMessenger)
    recordingFlutterApi = MobileWatchRecordingFlutterApi(binaryMessenger: binaryMessenger)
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

  /// Aufzeichnungen der Uhr im Eingang (#845).
  func takeRecordings() -> [String] {
    WatchRecordingInbox.applicationSupport()?.pendingJSON() ?? []
  }

  /// Dart hat die Aufzeichnung angelegt oder kannte sie schon: Eingang leeren und der Uhr
  /// bestätigen. Geht die Bestätigung verloren, sendet die Uhr erneut, und Dart bestätigt wieder.
  func confirmRecording(_ id: String) {
    guard GainerWatchRecording.isValidId(id) else { return }
    WatchRecordingInbox.applicationSupport()?.remove(id)
    session?.transferUserInfo([GainerWatchWire.recordingAckKey: id])
  }

  // MARK: - Rückrufe

  fileprivate func recordingsArrived() {
    let api = recordingFlutterApi
    Task { try? await api?.watchRecordingsAvailable() }
  }

  fileprivate func sessionStateChanged() {
    sendState()
  }

  /// Verarbeitet erst Energie und Distanz, dann Puls oder Befehl: Ein Befehl wie „Beenden“
  /// trägt den Endstand, den Dart beim Beenden schon kennen muss. Intern statt fileprivate,
  /// damit `WatchTests` Befehle einspielen kann.
  func receive(_ message: GainerWatchMessage) {
    if let metrics = Self.metrics(in: message, for: state) {
      monitor?.receiveWatchMetrics(metrics)
    }
    if let heartRate = message.validHeartRate {
      monitor?.receiveWatchHeartRate(bpm: heartRate.bpm, at: heartRate.at)
      return
    }
    guard message.schemaVersion == GainerWatchWire.schemaVersion,
      let command = message.command,
      let sessionId = message.sessionId, Self.isPlausibleId(sessionId),
      message.setId.map(Self.isPlausibleId) ?? true,
      let platformCommand = Self.platformCommand(command, sessionId: sessionId, from: message)
    else { return }
    pending.append(PendingCommand(command: platformCommand, receivedAt: Date()))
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

  /// Gültige Messwerte der Nachricht für die laufende Einheit; nur Cardio und Krafttraining.
  nonisolated static func metrics(in message: GainerWatchMessage, for state: GainerWatchState)
    -> GainerWatchMetrics?
  {
    guard state.kind == .cardio || state.kind == .strength, let sessionId = state.sessionId
    else { return nil }
    return message.validMetrics(for: sessionId)
  }

  /// Befehl für Dart. Werte gibt es nur bei „Satz erledigt“ (#832): Ein nicht endliches
  /// Gewicht verwirft den ganzen Befehl (nil), eine nicht positive Drehzeit gilt als keine
  /// Drehung. Grenzen und Übernahme prüft Dart wie eine Eingabe am iPhone.
  nonisolated static func platformCommand(
    _ command: GainerWatchCommandType, sessionId: String, from message: GainerWatchMessage
  ) -> PlatformWatchCommand? {
    var result = PlatformWatchCommand(
      type: command.rawValue, sessionId: sessionId, setId: message.setId,
      deltaSeconds: message.deltaSeconds.map { Int64($0) })
    guard command == .completeSet else { return result }
    if let weightKg = message.weightKg, !weightKg.isFinite { return nil }
    result.weightKg = message.weightKg
    result.repetitions = message.repetitions.map { Int64($0) }
    result.durationSeconds = message.setDurationSeconds.map { Int64($0) }
    result.distanceMeters = message.setDistanceMeters.map { Int64($0) }
    result.editedAtUtcEpochMilliseconds = message.editedAtMs.flatMap { $0 > 0 ? $0 : nil }
    return result
  }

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
    case "Hiking": return .hiking
    case "OutdoorCycling": return .cycling
    case "Rowing": return .rowing
    case "Elliptical": return .elliptical
    case "SkiErgometer": return .crossCountrySkiing
    case "StairStepper": return .stairClimbing
    case "Treadmill": return .running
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
      restRemainingSeconds: state.restRemainingSeconds.map { Int(clamping: $0) },
      pausedAtMs: kind == .cardio ? state.pausedAtUtcEpochMilliseconds : nil,
      pausedSeconds: kind == .cardio ? state.pausedSeconds.map { Int(clamping: max($0, 0)) } : nil
    )
    guard result.isValid else { return nil }
    let progress = withSetProgress(withWatchValues(result, from: state), from: state)
    return withSetInput(progress, from: state)
  }

  /// Längster Text „zuletzt …“, den die Uhr übernimmt.
  nonisolated static let maxPreviousTextLength = 64

  /// Werte-Eingabe (#832) nur für Krafttraining mit offenem Satz; unplausible Startwerte
  /// (nicht endlich, negativ, über den Grenzen) werden leer, eine nicht positive Änderungszeit
  /// gilt als keine Änderung.
  nonisolated static func withSetInput(_ result: GainerWatchState, from state: PlatformWatchState)
    -> GainerWatchState
  {
    guard result.kind == .strength, result.setId != nil,
      let input = state.setInput.flatMap(setInput(from:))
    else { return result }
    var next = result
    next.setInput = input
    return next
  }

  /// Startwerte aus Dart für Uhr und Live-Aktivität; nil ohne plausible Übungsart oder Einheit.
  nonisolated static func setInput(from input: PlatformWatchSetInput) -> GainerWatchSetInput? {
    guard isPlausibleId(input.exerciseKind), isPlausibleId(input.weightUnit) else { return nil }
    return GainerWatchSetInput(
      exerciseKind: input.exerciseKind,
      weightUnit: input.weightUnit,
      weightKg: input.weightKg.flatMap {
        $0.isFinite && (0...GainerWatchSetDraft.maxWeightKg).contains($0) ? $0 : nil
      },
      repetitions: input.repetitions.flatMap {
        (0...Int64(GainerWatchSetDraft.maxRepetitions)).contains($0) ? Int($0) : nil
      },
      durationSeconds: GainerWatchSetDraft.plausible(
        input.durationSeconds.flatMap { Int(exactly: $0) },
        max: GainerWatchSetDraft.maxDurationSeconds),
      distanceMeters: GainerWatchSetDraft.plausible(
        input.distanceMeters.flatMap { Int(exactly: $0) },
        max: GainerWatchSetDraft.maxDistanceMeters),
      previousText: input.previousText.flatMap {
        !$0.isEmpty && $0.count <= maxPreviousTextLength ? $0 : nil
      },
      valuesChangedAtMs: input.valuesChangedAtUtcEpochMilliseconds.flatMap { $0 > 0 ? $0 : nil })
  }

  /// Höchstzahl der Sätze einer Übung, die die Uhr als Punkte zeigt.
  nonisolated static let maxSetCount = 100

  /// Satzpunkte und Trainingsstand (#821) nur für Krafttraining und nur stimmig:
  /// 1 ≤ Position ≤ Anzahl ≤ `maxSetCount` und ein Status je Satz; sonst ohne Satzpunkte.
  nonisolated static func withSetProgress(_ result: GainerWatchState, from state: PlatformWatchState)
    -> GainerWatchState
  {
    guard result.kind == .strength else { return result }
    var next = result
    next.isWarmup = state.isWarmup
    next.nextIsNewExercise = state.nextIsNewExercise
    next.allSetsDone = state.allSetsDone
    next.hasSets = state.hasSets
    if let position = state.setPosition, let count = state.setCount, let done = state.setsDone,
      (1...Int64(maxSetCount)).contains(count), (1...count).contains(position),
      done.count == Int(count)
    {
      next.setPosition = Int(position)
      next.setCount = Int(count)
      next.setsDone = done
    }
    return next
  }

  /// Gezählte Uhrwerte (#831) nur für Cardio und Krafttraining und nur plausibel.
  nonisolated static func withWatchValues(_ result: GainerWatchState, from state: PlatformWatchState)
    -> GainerWatchState
  {
    guard result.kind == .cardio || result.kind == .strength else { return result }
    var next = result
    next.activeEnergyKcal = GainerWatchMetrics.plausible(
      state.activeEnergyKcal, limit: GainerWatchMetrics.maxEnergyKcal)
    next.distanceMeters = GainerWatchMetrics.plausible(
      state.distanceMeters, limit: GainerWatchMetrics.maxDistanceMeters)
    return next
  }
}
