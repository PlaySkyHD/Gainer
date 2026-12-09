import Foundation

/// Vertrag zwischen iPhone-App und Watch-App. Beide Targets kompilieren diese Datei.
/// Übertragen wird JSON als `Data` unter `GainerWatchWire.payloadKey`; Unbekanntes wird verworfen.
enum GainerWatchWire {
  static let payloadKey = "gainer.watch.v1"
  static let schemaVersion = 1

  static func encode<T: Encodable>(_ value: T) -> [String: Any]? {
    guard let data = encodeData(value) else { return nil }
    return [payloadKey: data]
  }

  static func decode<T: Decodable>(_ type: T.Type, from dictionary: [String: Any]) -> T? {
    guard let data = dictionary[payloadKey] as? Data else { return nil }
    return decodeData(type, from: data)
  }

  /// JSON ohne Wörterbuch, für Daten über die gespiegelte Workout-Sitzung.
  static func encodeData<T: Encodable>(_ value: T) -> Data? {
    try? JSONEncoder().encode(value)
  }

  static func decodeData<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
    try? JSONDecoder().decode(type, from: data)
  }
}

enum GainerWatchKind: String, Codable {
  case idle
  case cardio
  case recovery
  case strength
  case measurement
}

struct GainerWatchZone: Codable, Equatable {
  let number: Int
  let lowerBpm: Int
  let upperBpm: Int
}

/// Zustand der laufenden iPhone-Einheit, den die Uhr spiegelt.
struct GainerWatchState: Codable, Equatable {
  var schemaVersion: Int = GainerWatchWire.schemaVersion
  var kind: GainerWatchKind
  var sessionId: String?
  var title: String?
  var startedAtMs: Int64?
  var zones: [GainerWatchZone] = []
  var exerciseName: String?
  var setLabel: String?
  var targetText: String?
  var setId: String?
  var canCompleteSet: Bool = false
  var restEndsAtMs: Int64?
  var restRemainingSeconds: Int?
  /// Beginn der offenen Cardio-Pause; nil, solange die Einheit läuft.
  var pausedAtMs: Int64?
  /// Summe der abgeschlossenen Cardio-Pausen in Sekunden; nil = 0.
  var pausedSeconds: Int?

  static let idle = GainerWatchState(kind: .idle)

  var isPaused: Bool { pausedAtMs != nil }

  /// Bezug der laufenden Dauer: Start plus Summe der abgeschlossenen Pausen.
  var timerStart: Date? {
    startedAtMs.map {
      Date(timeIntervalSince1970: TimeInterval($0) / 1000 + TimeInterval(pausedSeconds ?? 0))
    }
  }

  /// Aktive Dauer in einer Pause (steht still); nil, solange die Einheit läuft.
  var pausedElapsedSeconds: Int? {
    guard let pausedAtMs, let startedAtMs else { return nil }
    return max(0, Int((pausedAtMs - startedAtMs) / 1000) - (pausedSeconds ?? 0))
  }

  /// Pause und Fortsetzen gibt es nur für eine laufende Cardio-Einheit; das iPhone ist
  /// Quelle des Zustands, ohne erreichbares iPhone sind beide deaktiviert.
  var offersPause: Bool { kind == .cardio && sessionId != nil }

  func canTogglePause(phoneReachable: Bool) -> Bool {
    offersPause && phoneReachable
  }

  var isValid: Bool {
    schemaVersion == GainerWatchWire.schemaVersion && (kind == .idle || sessionId?.isEmpty == false)
  }

  /// Zone 1–5 zum Puls, nil ohne Zonen oder unterhalb der ersten Zone.
  func zone(for bpm: Int) -> Int? {
    zones.last { bpm >= $0.lowerBpm }?.number
  }

  /// Ohne erreichbares iPhone kann die Uhr die Einheit nicht beenden. Läuft ihre Sitzung,
  /// bietet sie dann „Auf der Uhr beenden“ an: Das beendet nur die Pulsmessung der Uhr
  /// und verwirft ihr Workout; auf dem iPhone ändert sich nichts.
  func offersLocalClose(phoneReachable: Bool, workoutRunning: Bool) -> Bool {
    kind != .idle && !phoneReachable && workoutRunning
  }
}

enum GainerWatchCommandType: String, Codable {
  case completeSet
  case end
  case pause
  case resume
}

/// Nachricht der Uhr an das iPhone: ein Pulswert oder ein Befehl.
struct GainerWatchMessage: Codable, Equatable {
  var schemaVersion: Int = GainerWatchWire.schemaVersion
  var bpm: Int?
  var atMs: Int64?
  var command: GainerWatchCommandType?
  var sessionId: String?
  var setId: String?

  static func heartRate(_ bpm: Int, at date: Date) -> GainerWatchMessage {
    GainerWatchMessage(bpm: bpm, atMs: Int64(date.timeIntervalSince1970 * 1000))
  }

  static func command(_ type: GainerWatchCommandType, sessionId: String, setId: String? = nil)
    -> GainerWatchMessage
  {
    GainerWatchMessage(command: type, sessionId: sessionId, setId: setId)
  }

  /// Plausibler Pulswert (25–250 bpm) oder nil.
  var validHeartRate: (bpm: Int, at: Date)? {
    guard schemaVersion == GainerWatchWire.schemaVersion, let bpm, let atMs,
      (25...250).contains(bpm), atMs > 0
    else { return nil }
    return (bpm, Date(timeIntervalSince1970: TimeInterval(atMs) / 1000))
  }
}
