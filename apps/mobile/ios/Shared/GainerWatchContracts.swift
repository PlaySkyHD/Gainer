import Foundation

/// Vertrag zwischen iPhone-App und Watch-App. Beide Targets kompilieren diese Datei.
/// Übertragen wird JSON als `Data` unter `GainerWatchWire.payloadKey`; Unbekanntes wird verworfen.
enum GainerWatchWire {
  static let payloadKey = "gainer.watch.v1"
  static let schemaVersion = 1
  /// Metadaten-Schlüssel einer übertragenen Aufzeichnung (`transferFile`, #845): ihre ID.
  static let recordingKey = "gainer.watch.recording"
  /// User-Info-Schlüssel der Bestätigung des iPhones (`transferUserInfo`): die ID.
  static let recordingAckKey = "gainer.watch.ack"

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
  // Ab #821, alle optional: Ältere Gegenstellen lassen sie weg bzw. ignorieren sie.
  /// Position des offenen Satzes in seiner Übung (1-basiert) und Zahl ihrer Sätze.
  var setPosition: Int?
  var setCount: Int?
  /// Erfasst-Status jedes Satzes der aktuellen Übung in Satzreihenfolge.
  var setsDone: [Bool]?
  var isWarmup: Bool?
  /// Der offene Satz gehört zu einer anderen Übung als der zuletzt erledigte.
  var nextIsNewExercise: Bool?
  /// Kein offener Satz mehr, mindestens einer erledigt.
  var allSetsDone: Bool?
  /// Das Training hat mindestens einen Satz. Nur ein iPhone ab #821 sendet das Feld.
  var hasSets: Bool?
  /// Vom iPhone nach der Zählregel gezählte Uhrwerte der Einheit (#831).
  var activeEnergyKcal: Double?
  var distanceMeters: Double?
  /// Werte-Eingabe mit der Krone für den nächsten offenen Satz (#832). Nur ein iPhone, das
  /// Werte in „Satz erledigt“ versteht, sendet das Feld; ohne es sendet die Uhr keine Werte.
  var setInput: GainerWatchSetInput?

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

  /// Das iPhone versteht „±15 s“ und „Pause beenden“ (ab #821); ein älteres verwirft sie.
  var acceptsRestCommands: Bool { kind == .strength && hasSets != nil }

  /// Gleicher Stand bis auf die gedrosselten Uhrwerte (#821). Ein neuer Energie- oder
  /// Distanzwert ist keine Antwort auf einen Befehl und gibt dessen Knopf nicht frei.
  func matchesIgnoringWatchValues(_ other: GainerWatchState) -> Bool {
    var aligned = other
    aligned.activeEnergyKcal = activeEnergyKcal
    aligned.distanceMeters = distanceMeters
    return aligned == self
  }
}

/// Startwerte und Rahmen der Kronen-Eingabe für den nächsten offenen Satz (#832). Übungsart und
/// Einheit stehen als Text, damit eine künftige Art nicht die Dekodierung des ganzen Zustands
/// bricht; eine unbekannte zeigt „Satz bereit“ ohne Krone.
struct GainerWatchSetInput: Codable, Equatable {
  /// `strength`, `bodyweightLoaded`, `bodyweightOnly`, `assisted`, `duration`, `durationLoaded`
  /// oder `carry` wie am iPhone.
  var exerciseKind: String
  /// `kg` oder `lbs`.
  var weightUnit: String
  /// Startwerte: Wert am iPhone, sonst Vorwert, sonst letzter erfasster Satz der Übung.
  var weightKg: Double?
  var repetitions: Int?
  /// Sekunden und Meter bei Übungen auf Zeit oder Strecke (#1189).
  var durationSeconds: Int?
  var distanceMeters: Int?
  /// Werte vom letzten Mal wie in der iPhone-Satzzeile, etwa „80 × 8“; nil ohne Vorwert.
  var previousText: String?
  /// Letzte Änderung eines Werts dieses Satzes am iPhone; nil ohne.
  var valuesChangedAtMs: Int64?
}

enum GainerWatchCommandType: String, Codable {
  case completeSet
  case end
  case pause
  case resume
  /// Pausentimer um `deltaSeconds` (±15) verschieben.
  case adjustRest
  /// Pausentimer beenden wie ✕ am iPhone.
  case endRest
}

/// Laufende Summen der Workout-Sitzung der Uhr für eine iPhone-Einheit (#831): aktive Energie
/// und Distanz (Gehen/Laufen und Rad) seit Beginn der Einheit auf der Uhr. Nil, wenn die Uhr den
/// Wert nicht misst.
struct GainerWatchMetrics: Equatable {
  /// Grenzen einer Einheit wie beim Speichern (20 000 kcal, 1 000 km).
  static let maxEnergyKcal = 20_000.0
  static let maxDistanceMeters = 1_000_000.0

  let sessionId: String
  let activeEnergyKcal: Double?
  let distanceMeters: Double?
  let at: Date

  var isEmpty: Bool { activeEnergyKcal == nil && distanceMeters == nil }

  /// Endlich, nicht negativ und höchstens [limit]; sonst nil.
  static func plausible(_ value: Double?, limit: Double) -> Double? {
    guard let value, value.isFinite, value >= 0, value <= limit else { return nil }
    return value
  }
}

/// Nachricht der Uhr an das iPhone: ein Pulswert, ein Befehl oder ein Stand der Messwerte.
/// Befehle tragen den aktuellen Stand mit, damit das iPhone ihn vor dem Befehl kennt.
/// Ältere Gegenstellen ignorieren die Messwert-Felder; das Schema bleibt 1.
struct GainerWatchMessage: Codable, Equatable {
  var schemaVersion: Int = GainerWatchWire.schemaVersion
  var bpm: Int?
  var atMs: Int64?
  var command: GainerWatchCommandType?
  var sessionId: String?
  var setId: String?
  /// Aktive Energie der Einheit in kcal (#831).
  var activeEnergyKcal: Double?
  /// Distanz der Einheit in Metern (#831).
  var distanceMeters: Double?
  /// Zeitpunkt des Stands von Energie und Distanz.
  var metricsAtMs: Int64?
  /// Verschiebung des Pausentimers in Sekunden für `adjustRest` (#821).
  var deltaSeconds: Int?
  /// Auf der Uhr gezeigte Werte für `completeSet` (#832); nil bei einer Uhr ohne Krone oder
  /// einem iPhone ohne Werte-Eingabe. Ein älteres iPhone ignoriert die Felder.
  var weightKg: Double?
  var repetitions: Int?
  /// Sekunden und Meter des Satzes (#1189); `distanceMeters` ist die Distanz der Einheit.
  var setDurationSeconds: Int?
  var setDistanceMeters: Int?
  /// Zeitpunkt der letzten Drehung; nil ohne Drehung.
  var editedAtMs: Int64?

  static func heartRate(_ bpm: Int, at date: Date) -> GainerWatchMessage {
    GainerWatchMessage(bpm: bpm, atMs: Int64(date.timeIntervalSince1970 * 1000))
  }

  static func command(
    _ type: GainerWatchCommandType, sessionId: String, setId: String? = nil,
    deltaSeconds: Int? = nil, values: GainerWatchSetValues? = nil,
    metrics: GainerWatchMetrics? = nil
  ) -> GainerWatchMessage {
    var message = GainerWatchMessage(command: type, sessionId: sessionId, setId: setId)
    message.deltaSeconds = deltaSeconds
    if type == .completeSet, let values {
      message.weightKg = values.weightKg
      message.repetitions = values.repetitions
      message.setDurationSeconds = values.durationSeconds
      message.setDistanceMeters = values.distanceMeters
      message.editedAtMs = values.editedAtMs
    }
    if let metrics, metrics.sessionId == sessionId { message.attach(metrics) }
    return message
  }

  /// Ein Stand der Messwerte ohne Puls und Befehl.
  static func metrics(_ metrics: GainerWatchMetrics) -> GainerWatchMessage {
    var message = GainerWatchMessage(sessionId: metrics.sessionId)
    message.attach(metrics)
    return message
  }

  private mutating func attach(_ metrics: GainerWatchMetrics) {
    activeEnergyKcal = metrics.activeEnergyKcal
    distanceMeters = metrics.distanceMeters
    metricsAtMs = Int64(metrics.at.timeIntervalSince1970 * 1000)
  }

  /// Plausibler Pulswert (25–250 bpm) oder nil.
  var validHeartRate: (bpm: Int, at: Date)? {
    guard schemaVersion == GainerWatchWire.schemaVersion, let bpm, let atMs,
      (25...250).contains(bpm), atMs > 0
    else { return nil }
    return (bpm, Date(timeIntervalSince1970: TimeInterval(atMs) / 1000))
  }

  /// Stand der Messwerte für die laufende Einheit [sessionId]; nil bei anderer Session, ohne
  /// Zeitpunkt oder ohne einen gültigen Wert. Ein unplausibler Wert (nicht endlich, negativ, über
  /// der Grenze der Einheit) fällt allein weg.
  func validMetrics(for sessionId: String) -> GainerWatchMetrics? {
    guard schemaVersion == GainerWatchWire.schemaVersion, self.sessionId == sessionId,
      let metricsAtMs, metricsAtMs > 0
    else { return nil }
    let metrics = GainerWatchMetrics(
      sessionId: sessionId,
      activeEnergyKcal: GainerWatchMetrics.plausible(
        activeEnergyKcal, limit: GainerWatchMetrics.maxEnergyKcal),
      distanceMeters: GainerWatchMetrics.plausible(
        distanceMeters, limit: GainerWatchMetrics.maxDistanceMeters),
      at: Date(timeIntervalSince1970: TimeInterval(metricsAtMs) / 1000))
    return metrics.isEmpty ? nil : metrics
  }
}
