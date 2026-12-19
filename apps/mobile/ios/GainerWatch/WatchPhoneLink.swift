import Foundation
import WatchConnectivity

/// Reicht die WCSession-Rückrufe an den Main Actor weiter; dekodiert wird vorher.
private final class WatchPhoneBridge: NSObject, WCSessionDelegate {
  weak var owner: WatchPhoneLink?

  private func onMain(_ body: @escaping @MainActor (WatchPhoneLink) -> Void) {
    Task { @MainActor [weak self] in
      if let owner = self?.owner { body(owner) }
    }
  }

  func session(
    _ session: WCSession,
    activationDidCompleteWith _: WCSessionActivationState,
    error _: Error?
  ) {
    let state = GainerWatchWire.decode(GainerWatchState.self, from: session.receivedApplicationContext)
    let reachable = session.isReachable
    onMain { link in
      link.reachabilityChanged(reachable)
      if let state { link.apply(state) }
      link.sendPendingRecordings()
    }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    let reachable = session.isReachable
    onMain { link in
      link.reachabilityChanged(reachable)
      link.sendPendingRecordings()
    }
  }

  /// Bestätigung des iPhones für eine Aufzeichnung der Uhr (#845).
  func session(_: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
    guard let id = userInfo[GainerWatchWire.recordingAckKey] as? String else { return }
    onMain { _ in WatchOutdoorRecorder.shared.acknowledge(id) }
  }

  func session(_: WCSession, didFinish _: WCSessionFileTransfer, error _: Error?) {
    // Nichts zu tun: Eine gescheiterte Übertragung sendet der nächste Anlass erneut (Aktivierung,
    // Erreichbarkeit, Rückkehr in die App); ein sofortiger Neuversuch liefe bei dauerhaftem Fehler
    // in eine Schleife.
  }

  func session(_: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    guard let state = GainerWatchWire.decode(GainerWatchState.self, from: applicationContext) else { return }
    onMain { $0.apply(state) }
  }

  func session(_: WCSession, didReceiveMessage message: [String: Any]) {
    guard let state = GainerWatchWire.decode(GainerWatchState.self, from: message) else { return }
    onMain { $0.apply(state) }
  }
}

/// Verbindung zum iPhone: empfängt den Zustand der laufenden Einheit und sendet Puls,
/// Energie und Distanz sowie Befehle. Befehle gelten nur für die Session-ID, die das iPhone
/// zuletzt gemeldet hat, und tragen den aktuellen Stand von Energie und Distanz mit.
@MainActor
final class WatchPhoneLink: ObservableObject {
  static let shared = WatchPhoneLink()

  @Published private(set) var state = GainerWatchState.idle
  /// iPhone erreichbar über WatchConnectivity oder die gespiegelte Workout-Sitzung.
  @Published private(set) var isReachable = false
  /// Befehl, der gesendet und vom iPhone noch nicht durch einen neuen Zustand beantwortet ist.
  @Published private(set) var pendingCommand: GainerWatchCommandType?
  /// Werte-Eingabe der Krone für den nächsten offenen Satz (#832); nil ohne `setInput` des
  /// iPhones. Nur im Arbeitsspeicher: Nach einem Neustart gelten die Werte des iPhones.
  @Published private(set) var setDraft: GainerWatchSetDraft?

  private let bridge = WatchPhoneBridge()
  private var activated = false
  private var connectivityReachable = false
  private var mirrored = false

  init() {
    bridge.owner = self
  }

  func activate() {
    guard !activated, WCSession.isSupported() else { return }
    activated = true
    let session = WCSession.default
    session.delegate = bridge
    session.activate()
  }

  /// Sendet Puls, Messwerte oder Befehl bevorzugt über die gespiegelte Workout-Sitzung, sonst
  /// über WatchConnectivity, wenn das iPhone erreichbar ist; beides weckt die iPhone-App.
  /// Ein verlorener Pulswert ist eine Lücke wie beim Gurt; Energie und Distanz sind Summen, der
  /// nächste Stand holt einen verlorenen nach.
  @discardableResult
  func send(_ message: GainerWatchMessage) -> Bool {
    guard let data = GainerWatchWire.encodeData(message) else { return false }
    let workout = WatchWorkoutManager.shared
    if workout.isRunning {
      Task {
        if await workout.sendToPhone(data) { return }
        self.sendViaConnectivity(data)
      }
      return true
    }
    return sendViaConnectivity(data)
  }

  @discardableResult
  private func sendViaConnectivity(_ data: Data) -> Bool {
    let session = WCSession.default
    guard session.activationState == .activated, session.isReachable else { return false }
    session.sendMessage(
      [GainerWatchWire.payloadKey: data], replyHandler: nil,
      errorHandler: { _ in
        // Verloren gegangene Befehle schickt die Uhr nicht erneut: Der Nutzer sieht den
        // Zustand des iPhones und tippt bei Bedarf noch einmal.
      })
    return true
  }

  /// Überträgt jede beendete, unbestätigte Aufzeichnung der Uhr (#845), die nicht schon unterwegs
  /// ist. `transferFile` stellt im Hintergrund zu, auch ohne erreichbares iPhone.
  func sendPendingRecordings() {
    guard activated, WCSession.isSupported() else { return }
    let session = WCSession.default
    guard session.activationState == .activated else { return }
    let outstanding = Set(
      session.outstandingFileTransfers.compactMap {
        $0.file.metadata?[GainerWatchWire.recordingKey] as? String
      })
    for file in WatchOutdoorRecorder.shared.pendingFiles() where !outstanding.contains(file.id) {
      session.transferFile(file.url, metadata: [GainerWatchWire.recordingKey: file.id])
    }
  }

  /// Führt eine Aktion der Anzeige aus. Befehle an das iPhone wirken dort wie die Tasten der
  /// App; das iPhone entscheidet und schickt den neuen Zustand zurück. „Auf der Uhr beenden“
  /// beendet nur die Sitzung der Uhr.
  func perform(_ action: GainerWatchScreen.Action) {
    switch action {
    case .completeSet(let setId): completeSet(setId)
    case .adjustRest(let deltaSeconds): sendCommand(.adjustRest, deltaSeconds: deltaSeconds)
    case .endRest: sendCommand(.endRest)
    case .end: sendCommand(.end)
    case .pause: sendCommand(.pause)
    case .resume: sendCommand(.resume)
    case .closeOnWatch: WatchWorkoutManager.shared.finish()
    }
  }

  /// Wendet den Rohwert der Krone auf `field` an; die View setzt danach ggf. ihre Krone zurück.
  func turn(_ field: GainerWatchSetDraft.Field, crown: Double) -> GainerWatchSetDraft.Turn {
    updateDraft { $0.turn(field, crown: crown, at: Date()) }
  }

  /// Eine Stufe nach oben oder unten, etwa per VoiceOver.
  func step(_ field: GainerWatchSetDraft.Field, by direction: Int) -> GainerWatchSetDraft.Turn {
    updateDraft { $0.step(field, by: direction, at: Date()) }
  }

  private func updateDraft(
    _ change: (inout GainerWatchSetDraft) -> GainerWatchSetDraft.Turn
  ) -> GainerWatchSetDraft.Turn {
    guard var draft = setDraft else { return GainerWatchSetDraft.Turn() }
    let turn = change(&draft)
    if draft != setDraft { setDraft = draft }
    return turn
  }

  /// „Satz erledigt“: Bietet das iPhone die Werte-Eingabe an, sendet die Uhr die gezeigten
  /// Werte und die Zeit der letzten Drehung, sonst wie bisher nur die Satz-ID.
  private func completeSet(_ setId: String) {
    guard state.setInput != nil, let draft = setDraft, draft.setId == setId else {
      sendCommand(.completeSet, setId: setId)
      return
    }
    guard draft.isComplete else { return }
    sendCommand(.completeSet, setId: setId, values: draft.values)
  }

  private func sendCommand(
    _ type: GainerWatchCommandType, setId: String? = nil, deltaSeconds: Int? = nil,
    values: GainerWatchSetValues? = nil
  ) {
    // Ohne erreichbaren Weg nicht senden, sonst bliebe der Knopf 5 s gesperrt. Pulswerte
    // versucht `send` dagegen immer, damit die Spiegelung nach einem Abbruch wieder greift.
    guard pendingCommand == nil, isReachable, let sessionId = state.sessionId else { return }
    let metrics = WatchWorkoutManager.shared.currentMetrics()
    let message = GainerWatchMessage.command(
      type, sessionId: sessionId, setId: setId, deltaSeconds: deltaSeconds, values: values,
      metrics: metrics)
    guard send(message) else { return }
    pendingCommand = type
    // Antwortet das iPhone nicht mit einem neuen Zustand, wird der Knopf wieder frei.
    Task { [weak self] in
      try? await Task.sleep(nanoseconds: 5_000_000_000)
      self?.pendingCommand = nil
    }
  }

  fileprivate func reachabilityChanged(_ reachable: Bool) {
    connectivityReachable = reachable
    isReachable = connectivityReachable || mirrored
  }

  func mirroringChanged(_ mirrored: Bool) {
    self.mirrored = mirrored
    isReachable = connectivityReachable || mirrored
  }

  fileprivate func apply(_ next: GainerWatchState) {
    guard next.isValid else { return }
    let wasActive = state.kind != .idle
    if !next.matchesIgnoringWatchValues(state) { pendingCommand = nil }
    state = next
    let draft = GainerWatchSetDraft.adopting(setDraft, state: next)
    if draft != setDraft { setDraft = draft }
    WatchWorkoutManager.shared.phoneStateChanged(next)
    // Die Einheit auf dem iPhone ist vorbei: Sitzung beenden und Workout verwerfen.
    if wasActive, next.kind == .idle {
      WatchWorkoutManager.shared.finish()
    }
  }
}
