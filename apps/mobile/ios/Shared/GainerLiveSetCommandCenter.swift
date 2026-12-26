import Foundation

/// „Satz erledigt“ der Live-Aktivität auf dem Weg zu Dart (#1188).
struct GainerLiveSetCommand: Equatable {
  let id: String
  let sessionId: String
  let setId: String
  let values: GainerWatchSetValues
  /// Danach meldet die Karte „Nicht bestätigt“; Dart darf dann nichts mehr ändern.
  let expiresAt: Date
}

/// Hält „Satz erledigt“, bis Dart es abholt, und wartet begrenzt auf das Ergebnis. Reine Logik
/// ohne ActivityKit und Flutter.
@MainActor
final class GainerLiveSetCommandCenter {
  enum Outcome {
    /// Dart hat den Befehl bearbeitet; die Karte zeigt den Stand der App.
    case confirmed
    /// Keine Antwort in der Frist oder das Speichern scheiterte.
    case unconfirmed
    /// Weiterer Tipp, während ein Befehl läuft oder kurz danach.
    case ignored
  }

  /// So lange darf der Intent auf Dart warten.
  nonisolated static let timeout: TimeInterval = 8
  /// Die Karte zeigt nach dem Erfassen schon den nächsten Satz; ein Doppeltipp träfe ihn.
  nonisolated static let repeatGuard: TimeInterval = 1

  /// Meldet Dart einen neuen Befehl.
  var onAvailable: (@MainActor () -> Void)?

  private let timeout: TimeInterval
  private let now: () -> Date
  private var waiting: [GainerLiveSetCommand] = []
  private var continuations: [String: CheckedContinuation<Bool, Never>] = [:]
  private var running: (sessionId: String, setId: String)?
  private var lastConfirmedAt: Date?

  init(
    timeout: TimeInterval = GainerLiveSetCommandCenter.timeout,
    now: @escaping () -> Date = Date.init
  ) {
    self.timeout = timeout
    self.now = now
  }

  /// Reiht den Befehl ein und wartet auf `finish`. Holt Dart ihn nicht rechtzeitig ab, ist er
  /// danach entfernt; einen schon abgeholten verwirft Dart nach `expiresAt`.
  func submit(sessionId: String, setId: String, values: GainerWatchSetValues) async -> Outcome {
    if running != nil { return .ignored }
    if let last = lastConfirmedAt, now().timeIntervalSince(last) < Self.repeatGuard {
      return .ignored
    }
    running = (sessionId, setId)
    defer { running = nil }
    let command = GainerLiveSetCommand(
      id: UUID().uuidString.lowercased(), sessionId: sessionId, setId: setId, values: values,
      expiresAt: now().addingTimeInterval(timeout))
    waiting.append(command)
    let limit = UInt64(timeout * 1_000_000_000)
    let expiry = Task { [weak self] in
      try? await Task.sleep(nanoseconds: limit)
      guard !Task.isCancelled else { return }
      self?.finish(command.id, confirmed: false)
    }
    defer { expiry.cancel() }
    let confirmed = await withCheckedContinuation { continuation in
      continuations[command.id] = continuation
      onAvailable?()
    }
    guard confirmed else { return .unconfirmed }
    lastConfirmedAt = now()
    return .confirmed
  }

  /// Ob „Satz erledigt“ gerade für diesen Satz läuft. Seine Werte stehen dann fest: Eine
  /// Anpassung änderte nur noch die Anzeige (#1208).
  func isCompleting(sessionId: String, setId: String) -> Bool {
    guard let running else { return false }
    return running == (sessionId, setId)
  }

  /// Liefert und leert die wartenden Befehle.
  func take() -> [GainerLiveSetCommand] {
    defer { waiting.removeAll() }
    return waiting
  }

  /// Ergebnis eines Befehls; ein unbekannter oder schon beendeter ändert nichts.
  func finish(_ id: String, confirmed: Bool) {
    waiting.removeAll { $0.id == id }
    continuations.removeValue(forKey: id)?.resume(returning: confirmed)
  }

  /// Verwirft alle Befehle, etwa beim Abmelden.
  func cancelAll() {
    for id in Array(continuations.keys) { finish(id, confirmed: false) }
  }
}
