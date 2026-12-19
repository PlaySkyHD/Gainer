import Foundation

/// Outdoor-Einheit, die die Uhr selbst aufzeichnet (#845): Inhalt der Datei
/// `Application Support/gainer-watch-recordings/<id>.json` auf der Uhr und im Eingang des
/// iPhones. Dart liest dasselbe JSON (`WatchRecording.tryParse`). Die Strecke steht in Spalten
/// wie `GpsTrack.toJson`, Pausen in ganzen Sekunden ab Start wie `CardioPause`.
struct GainerWatchRecording: Codable, Equatable {
  static let currentSchemaVersion = 1
  /// Darunter fragt die Uhr „Speichern“ oder „Verwerfen“ (wie „Beenden von der Uhr“).
  static let minimumActiveSeconds = 60
  /// So oft sichert die Uhr die Datei während der Aufzeichnung.
  static let checkpointIntervalMs: Int64 = 10_000
  /// Pulswerte außerhalb verwirft die Uhr wie das iPhone.
  static let heartRateRange = 25...250
  /// Grenzen, die das iPhone prüft (`CardioPause.maxPauses`, `WatchRecording.maxDuration`).
  static let maxPauses = 200
  static let maxDurationMs: Int64 = 24 * 60 * 60 * 1000

  var schemaVersion = GainerWatchRecording.currentSchemaVersion
  /// UUID; wird die Session-ID der Cardio-Einheit.
  var id: String
  /// Wire-Name: `Running`, `Walking`, `Hiking` oder `OutdoorCycling`.
  var activityType: String
  /// Start auf ganze Sekunden.
  var startedAtMs: Int64
  /// Nil, solange die Aufzeichnung läuft.
  var endedAtMs: Int64?
  /// Letzte Sicherung; Ende nach einem Abbruch ohne „Beenden“.
  var checkpointAtMs: Int64
  /// Abgeschlossene Pausen `[Beginn, Ende]` in ganzen Sekunden ab Start.
  var pauses: [[Int64]] = []
  /// Beginn der offenen Pause.
  var pausedAtMs: Int64?
  /// Letztes Fortsetzen; Orte davor gehören in die Pause.
  var resumedAtMs: Int64?
  /// Mit Strecke gestartet (Standort freigegeben).
  var trackRecorded: Bool
  var offsetsMs: [Int64] = []
  var latitudesE6: [Int64] = []
  var longitudesE6: [Int64] = []
  var altitudesDm: [Int64?] = []
  /// Indizes der Punkte, die nach einer Pause ein neues Segment beginnen (nur für die Anzeige).
  var segmentStarts: [Int] = []
  /// Pulsproben `[Versatz in ms ab Start, bpm]`.
  var heartRate: [[Int64]] = []
  /// Summen der Workout-Sitzung; die Distanz gilt nur ohne Strecke.
  var activeEnergyKcal: Double?
  var distanceMeters: Double?
  /// Letzter Ort, auch ein verworfener: Genauigkeit in m und Zeitpunkt.
  var latestAccuracyMeters: Double?
  var latestFixAtMs: Int64?

  init(id: String, activityType: String, startedAt: Date, trackRecorded: Bool) {
    self.id = id
    self.activityType = activityType
    let start = Int64(startedAt.timeIntervalSince1970) * 1000
    self.startedAtMs = start
    self.checkpointAtMs = start
    self.trackRecorded = trackRecorded
  }

  static func isValidId(_ id: String) -> Bool {
    UUID(uuidString: id) != nil
  }

  var isFinished: Bool { endedAtMs != nil }
  var isPaused: Bool { pausedAtMs != nil }
  var isCycling: Bool { GpsTrackFilter.isCycling(activityType) }
  var pointCount: Int { offsetsMs.count }

  var isConsistent: Bool {
    schemaVersion == Self.currentSchemaVersion && Self.isValidId(id)
      && GpsTrackFilter.gpsActivityTypes.contains(activityType)
      && latitudesE6.count == pointCount && longitudesE6.count == pointCount
      && altitudesDm.count == pointCount && (endedAtMs.map { $0 > startedAtMs } ?? true)
  }

  var lastPoint: GpsTrackPoint? { point(at: pointCount - 1) }

  func point(at index: Int) -> GpsTrackPoint? {
    guard index >= 0, index < pointCount, isConsistent else { return nil }
    return GpsTrackPoint(
      offsetMs: offsetsMs[index], latitudeE6: latitudesE6[index],
      longitudeE6: longitudesE6[index], altitudeDm: altitudesDm[index])
  }

  // MARK: - Aufnahme

  /// Nimmt einen Ort an; true, wenn ein Punkt dazukam. In der Pause und ohne Strecke merkt sie
  /// sich nur Genauigkeit und Zeit.
  @discardableResult
  mutating func receive(_ fix: GpsFix) -> Bool {
    latestAccuracyMeters = fix.horizontalAccuracy >= 0 ? fix.horizontalAccuracy : nil
    latestFixAtMs = GpsTrackFilter.milliseconds(fix.timestamp)
    guard trackRecorded, !isFinished, !isPaused else { return false }
    let notBefore = resumedAtMs ?? startedAtMs
    let last = lastPoint
    // Der erste Punkt nach einem Fortsetzen beginnt ein neues Segment (wie am iPhone).
    var startsSegment = false
    if let last, let resumedAtMs { startsSegment = last.offsetMs < resumedAtMs - startedAtMs }
    guard
      let point = GpsTrackFilter.point(
        for: fix, startedAtMs: startedAtMs, notBeforeMs: notBefore, last: last,
        cycling: isCycling, startsSegment: startsSegment)
    else { return false }
    if startsSegment { segmentStarts.append(pointCount) }
    offsetsMs.append(point.offsetMs)
    latitudesE6.append(point.latitudeE6)
    longitudesE6.append(point.longitudeE6)
    altitudesDm.append(point.altitudeDm)
    return true
  }

  /// Pulswert aus der Workout-Sitzung; in der Pause, vor dem Start oder unplausibel verworfen.
  mutating func receive(bpm: Int, at date: Date) {
    let offset = GpsTrackFilter.milliseconds(date) - startedAtMs
    guard !isFinished, !isPaused, offset >= 0, Self.heartRateRange.contains(bpm) else { return }
    if let last = heartRate.last?.first, offset <= last { return }
    heartRate.append([offset, Int64(bpm)])
  }

  /// Summen der Workout-Sitzung (pausiert zählt sie nicht weiter).
  mutating func receive(energyKcal: Double?, distanceMeters: Double?) {
    if let energyKcal, energyKcal.isFinite, energyKcal >= 0 { activeEnergyKcal = energyKcal }
    if let distanceMeters, distanceMeters.isFinite, distanceMeters >= 0 {
      self.distanceMeters = distanceMeters
    }
  }

  /// Ab 200 Pausen pausiert die Uhr nicht mehr, sonst nähme das iPhone die Einheit nicht an.
  var canPause: Bool { !isFinished && !isPaused && pauses.count < Self.maxPauses }

  mutating func pause(at date: Date) {
    guard canPause else { return }
    pausedAtMs = GpsTrackFilter.milliseconds(date)
  }

  mutating func resume(at date: Date) {
    guard let pausedAtMs, !isFinished else { return }
    let nowMs = GpsTrackFilter.milliseconds(date)
    closePause(pausedAtMs: pausedAtMs, endMs: nowMs)
    resumedAtMs = nowMs
  }

  /// Beendet die Aufzeichnung. In einer Pause endet sie wie am iPhone zum Pausenbeginn; nach
  /// höchstens 24 h. Pausen nach dem Ende entfallen, eine darüber hinausreichende endet mit ihm,
  /// damit das iPhone die Einheit immer annimmt.
  mutating func finish(at date: Date) {
    guard !isFinished else { return }
    var endMs = pausedAtMs ?? GpsTrackFilter.milliseconds(date)
    endMs = min(max(endMs, startedAtMs + 1000), startedAtMs + Self.maxDurationMs)
    pausedAtMs = nil
    let endSeconds = (endMs - startedAtMs) / 1000
    pauses = pauses.compactMap { pause in
      let end = min(pause[1], endSeconds)
      return end > pause[0] ? [pause[0], end] : nil
    }
    endedAtMs = endMs
    checkpointAtMs = endMs
  }

  /// Ende nach Akku- oder App-Abbruch: die letzte Sicherung gilt als Ende.
  mutating func finishAfterInterruption() {
    finish(at: Date(timeIntervalSince1970: TimeInterval(checkpointAtMs) / 1000))
  }

  mutating func markCheckpoint(at date: Date) {
    guard !isFinished else { return }
    checkpointAtMs = max(checkpointAtMs, GpsTrackFilter.milliseconds(date))
  }

  /// Wie das iPhone: Sekunden ab Start, Pause nur ab 1 s, Beginn nach 0 und nach der vorigen.
  private mutating func closePause(pausedAtMs: Int64, endMs: Int64) {
    self.pausedAtMs = nil
    let start = max((pausedAtMs - startedAtMs) / 1000, 1, pauses.last?[1] ?? 0)
    let end = (endMs - startedAtMs) / 1000
    if end > start { pauses.append([start, end]) }
  }

  // MARK: - Dauer

  /// Pausen bis [nowMs] in ms, die offene eingeschlossen.
  func pausedMs(until nowMs: Int64) -> Int64 {
    let closed = pauses.reduce(Int64(0)) { $0 + ($1[1] - $1[0]) * 1000 }
    let open = pausedAtMs.map { max(0, nowMs - $0) } ?? 0
    return closed + open
  }

  /// Aktive Sekunden bis [date] bzw. bis zum Ende.
  func activeSeconds(at date: Date) -> Int {
    let nowMs = endedAtMs ?? GpsTrackFilter.milliseconds(date)
    return Int(max(0, nowMs - startedAtMs - pausedMs(until: nowMs)) / 1000)
  }

  /// Bezug der laufenden Dauer: Start plus abgeschlossene Pausen.
  var timerStart: Date {
    let closed = pauses.reduce(Int64(0)) { $0 + ($1[1] - $1[0]) * 1000 }
    return Date(timeIntervalSince1970: TimeInterval(startedAtMs + closed) / 1000)
  }

  func isLongEnough(at date: Date) -> Bool {
    activeSeconds(at: date) >= Self.minimumActiveSeconds
  }
}

/// GPS-Zustand wie „GPS-Zustand live“ am iPhone.
enum GainerWatchGpsLevel: Equatable {
  case searching
  case weak
  case good

  static let staleAfterMs: Int64 = 10_000
  static let goodAccuracyMeters = 10.0

  static func of(accuracy: Double?, fixAtMs: Int64?, nowMs: Int64) -> GainerWatchGpsLevel {
    guard let accuracy, let fixAtMs, nowMs - fixAtMs <= staleAfterMs,
      accuracy <= GpsTrackFilter.maxHorizontalAccuracyMeters
    else { return .searching }
    return accuracy <= goodAccuracyMeters ? .good : .weak
  }

  var label: String {
    switch self {
    case .searching: return "GPS sucht …"
    case .weak: return "GPS schwach"
    case .good: return "GPS gut"
    }
  }
}

/// Live-Werte aus der Strecke wie `GpsLiveTempo` in Dart: Distanz je Segment, Tempo zu Fuß aus
/// den letzten 200 m, km/h auf dem Rad aus den letzten 10 s aktiver Zeit.
struct GainerWatchLiveValues: Equatable {
  static let paceWindowMeters = 200.0
  static let speedWindowSeconds = 10.0
  static let staleAfterMs: Int64 = 10_000

  let distanceMeters: Double
  /// Sekunden je km (zu Fuß) bzw. nil.
  let paceSecondsPerKm: Double?
  /// km/h (Rad) bzw. nil.
  let speedKmh: Double?
  let averagePaceSecondsPerKm: Double?
  let averageSpeedKmh: Double?

  init(recording: GainerWatchRecording, now: Date) {
    let nowMs = recording.endedAtMs ?? GpsTrackFilter.milliseconds(now)
    var cumulative: [Double] = []
    var active: [Double] = []
    var total = 0.0
    let segmentStarts = Set(recording.segmentStarts)
    for index in 0..<recording.pointCount {
      guard let point = recording.point(at: index) else { break }
      if index > 0, !segmentStarts.contains(index), let previous = recording.point(at: index - 1) {
        total += GpsTrackFilter.distanceMeters(
          latitude1: Double(previous.latitudeE6) / 1_000_000,
          longitude1: Double(previous.longitudeE6) / 1_000_000,
          latitude2: Double(point.latitudeE6) / 1_000_000,
          longitude2: Double(point.longitudeE6) / 1_000_000)
      }
      cumulative.append(total)
      active.append(Self.activeSeconds(offsetMs: point.offsetMs, pauses: recording.pauses))
    }
    distanceMeters = total
    let activeNow = Double(recording.activeSeconds(at: now))
    let current =
      !recording.isPaused && !recording.isFinished
      && (recording.offsetsMs.last.map { nowMs - recording.startedAtMs - $0 <= Self.staleAfterMs }
        ?? false)
    if recording.isCycling {
      paceSecondsPerKm = nil
      averagePaceSecondsPerKm = nil
      averageSpeedKmh = total > 0 && activeNow > 0 ? total / activeNow * 3.6 : nil
      if current, let lastActive = active.last, let firstActive = active.first,
        lastActive - Self.speedWindowSeconds >= firstActive
      {
        let meters =
          total - Self.distance(atActive: lastActive - Self.speedWindowSeconds, cumulative, active)
        speedKmh = meters / Self.speedWindowSeconds * 3.6
      } else {
        speedKmh = nil
      }
    } else {
      speedKmh = nil
      averageSpeedKmh = nil
      averagePaceSecondsPerKm =
        total < Self.paceWindowMeters || activeNow <= 0 ? nil : activeNow / (total / 1000)
      if current, total >= Self.paceWindowMeters, let lastActive = active.last {
        let start = Self.latestActive(atDistance: total - Self.paceWindowMeters, cumulative, active)
        paceSecondsPerKm = (lastActive - start) / (Self.paceWindowMeters / 1000)
      } else {
        paceSecondsPerKm = nil
      }
    }
  }

  /// Aktive Sekunden zum Versatz: abzüglich der vorher beendeten Pausen.
  static func activeSeconds(offsetMs: Int64, pauses: [[Int64]]) -> Double {
    var seconds = Double(offsetMs) / 1000
    for pause in pauses where Double(pause[1]) <= seconds {
      seconds -= Double(pause[1] - pause[0])
    }
    return seconds
  }

  /// Distanz zur aktiven Zeit, linear zwischen zwei Punkten.
  static func distance(atActive seconds: Double, _ cumulative: [Double], _ active: [Double]) -> Double {
    guard let first = active.first, seconds > first else { return cumulative.first ?? 0 }
    for index in 1..<active.count where active[index] >= seconds {
      let span = active[index] - active[index - 1]
      guard span > 0 else { return cumulative[index] }
      let share = (seconds - active[index - 1]) / span
      return cumulative[index - 1] + share * (cumulative[index] - cumulative[index - 1])
    }
    return cumulative.last ?? 0
  }

  /// Späteste aktive Zeit, zu der die Distanz [meters] erreicht war, linear zwischen Punkten.
  static func latestActive(atDistance meters: Double, _ cumulative: [Double], _ active: [Double])
    -> Double
  {
    for index in stride(from: cumulative.count - 1, to: 0, by: -1) where cumulative[index - 1] <= meters {
      let span = cumulative[index] - cumulative[index - 1]
      guard span > 0 else { return active[index - 1] }
      let share = (meters - cumulative[index - 1]) / span
      return active[index - 1] + share * (active[index] - active[index - 1])
    }
    return active.first ?? 0
  }
}

/// Sportart der Startliste auf der Uhr.
struct GainerWatchActivity: Equatable, Identifiable {
  /// Wire-Name wie `CardioActivityType`.
  let activityType: String
  let title: String
  let systemImage: String

  var id: String { activityType }
}

/// Texte der Uhr für eine eigene Aufzeichnung (Entwurf in #845).
enum GainerWatchRecordingText {
  static let startHeading = "Draußen starten"
  static let startHint = "Geräte, Training und Ruhemessung startest du am iPhone."
  static let savedOnWatch = "Gespeichert auf der Uhr"
  static let handedOver = "Ans iPhone übergeben"
  static let waitingHint = "Geht ans iPhone, sobald es erreichbar ist."
  static let handedOverHint = "Karte, Splits und Apple Health am iPhone."
  static let shortTitle = "Kurze Einheit"
  static let shortQuestion = "Unter 1 Minute. Speichern oder verwerfen?"
  static let locationOffTitle = "Standort aus"
  static let locationOffText = "Ohne Standort zeichnet die Uhr keine Strecke auf."
  static let locationOffHint = "Freigabe: Einstellungen → Datenschutz → Ortungsdienste"
  static let startWithoutTrack = "Ohne Strecke starten"

  /// Sportarten der Startliste in dieser Reihenfolge.
  static let activities: [GainerWatchActivity] = [
    GainerWatchActivity(activityType: "Running", title: "Laufen", systemImage: "figure.run"),
    GainerWatchActivity(activityType: "Walking", title: "Gehen", systemImage: "figure.walk"),
    GainerWatchActivity(activityType: "Hiking", title: "Wandern", systemImage: "figure.hiking"),
    GainerWatchActivity(
      activityType: "OutdoorCycling", title: "Rad draußen", systemImage: "figure.outdoor.cycle"),
  ]

  static func title(_ activityType: String) -> String {
    activities.first { $0.activityType == activityType }?.title ?? "Draußen"
  }

  /// „1 Einheit wartet aufs iPhone“, „2 Einheiten warten aufs iPhone“; nil ohne.
  static func waiting(_ count: Int) -> String? {
    switch count {
    case ..<1: return nil
    case 1: return "1 Einheit wartet aufs iPhone"
    default: return "\(count) Einheiten warten aufs iPhone"
    }
  }

  /// „5:12“ für 312 s je km; „–“ ohne.
  static func pace(_ secondsPerKm: Double?) -> String {
    guard let secondsPerKm, secondsPerKm.isFinite, secondsPerKm > 0 else { return "–" }
    let seconds = Int(secondsPerKm.rounded())
    return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
  }

  /// „28,4“ km/h; „–“ ohne.
  static func speed(_ kmh: Double?) -> String {
    guard let kmh, kmh.isFinite, kmh >= 0 else { return "–" }
    let tenths = Int((kmh * 10).rounded())
    return "\(tenths / 10),\(tenths % 10)"
  }

  /// „4,21“ km; „–“ unter 5 m.
  static func kilometers(_ meters: Double?) -> String {
    meters.flatMap(GainerWatchScreen.kilometers) ?? "–"
  }

  /// „5 Minuten 12 pro Kilometer“ für VoiceOver.
  static func spokenPace(_ secondsPerKm: Double?) -> String? {
    guard let secondsPerKm, secondsPerKm.isFinite, secondsPerKm > 0 else { return nil }
    let seconds = Int(secondsPerKm.rounded())
    return "\(seconds / 60) Minuten \(seconds % 60) pro Kilometer"
  }
}

/// Anzeige einer eigenen Aufzeichnung auf der Uhr (#845): Hauptseite während der Aufzeichnung
/// und Zusammenfassung nach dem Ende. Ohne Karte und ohne Zonen.
struct GainerWatchRecordingScreen: Equatable {
  let title: String
  /// Nil ohne Strecke.
  let gps: GainerWatchGpsLevel?
  let isPaused: Bool
  /// Bezug der laufenden Dauer (Start plus abgeschlossene Pausen).
  let timerStart: Date
  let activeSeconds: Int
  let distanceText: String
  /// „Tempo“ zu Fuß, „km/h“ auf dem Rad.
  let tempoLabel: String
  let tempoText: String
  /// „Ø 5:20 /km“ bzw. „Ø 26,3 km/h“.
  let averageText: String
  let footer: GainerWatchScreen.Footer
  let accessibilityLabel: String

  static func make(recording: GainerWatchRecording, heartRate: Int?, now: Date)
    -> GainerWatchRecordingScreen
  {
    let live = GainerWatchLiveValues(recording: recording, now: now)
    let nowMs = GpsTrackFilter.milliseconds(now)
    let gps =
      recording.trackRecorded
      ? GainerWatchGpsLevel.of(
        accuracy: recording.latestAccuracyMeters, fixAtMs: recording.latestFixAtMs, nowMs: nowMs)
      : nil
    let hasTrack = recording.trackRecorded && recording.pointCount > 0
    let distance = hasTrack ? GainerWatchRecordingText.kilometers(live.distanceMeters) : "–"
    let cycling = recording.isCycling
    let tempo: String
    let average: String
    if !hasTrack {
      tempo = "–"
      average = "Ø –"
    } else if cycling {
      tempo = GainerWatchRecordingText.speed(live.speedKmh)
      average = "Ø \(GainerWatchRecordingText.speed(live.averageSpeedKmh)) km/h"
    } else {
      tempo = GainerWatchRecordingText.pace(live.paceSecondsPerKm)
      average = "Ø \(GainerWatchRecordingText.pace(live.averagePaceSecondsPerKm)) /km"
    }
    let footer = GainerWatchScreen.footer(
      heartRate: heartRate, energyKcal: recording.activeEnergyKcal, distanceMeters: nil)
    let active = recording.activeSeconds(at: now)
    var spoken = [GainerWatchRecordingText.spokenDuration(active)]
    if distance != "–" { spoken.append("Distanz \(distance) Kilometer") }
    if cycling, let speed = live.speedKmh {
      spoken.append("\(GainerWatchRecordingText.speed(speed)) Kilometer pro Stunde")
    } else if let pace = GainerWatchRecordingText.spokenPace(live.paceSecondsPerKm) {
      spoken.append("Tempo \(pace)")
    }
    if let averagePace = GainerWatchRecordingText.spokenPace(live.averagePaceSecondsPerKm) {
      spoken.append("Durchschnitt \(averagePace)")
    }
    spoken.append(footer.accessibilityLabel)
    if let gps { spoken.append(gps.label) }
    if recording.isPaused { spoken.insert("Pausiert", at: 0) }
    return GainerWatchRecordingScreen(
      title: GainerWatchRecordingText.title(recording.activityType),
      gps: gps,
      isPaused: recording.isPaused,
      timerStart: recording.timerStart,
      activeSeconds: active,
      distanceText: distance,
      tempoLabel: cycling ? "km/h" : "Tempo",
      tempoText: tempo,
      averageText: average,
      footer: footer,
      accessibilityLabel: spoken.joined(separator: ", "))
  }

  /// Großer Wert der Zusammenfassung: Distanz mit Strecke, sonst die Dauer.
  var summaryValue: (value: String, unit: String?) {
    distanceText == "–"
      ? (GainerWatchRecordingText.elapsed(activeSeconds), nil)
      : (distanceText, "km")
  }

  /// „24:12 · Ø 5:20 /km“; ohne Ø nur die Dauer, ohne Strecke leer (die Dauer steht groß).
  var summaryLine: String {
    guard distanceText != "–" else { return "" }
    let duration = GainerWatchRecordingText.elapsed(activeSeconds)
    return averageText.contains("–") ? duration : "\(duration) · \(averageText)"
  }
}

extension GainerWatchRecordingText {
  /// Wie `Text(timerInterval:)`: „18:20“, ab einer Stunde „1:02:05“.
  static func elapsed(_ seconds: Int) -> String {
    let clamped = max(seconds, 0)
    let minutesAndSeconds = String(format: "%02d:%02d", (clamped % 3600) / 60, clamped % 60)
    guard clamped >= 3600 else { return "\(clamped / 60):" + String(format: "%02d", clamped % 60) }
    return "\(clamped / 3600):" + minutesAndSeconds
  }

  /// „24 Minuten 12 Sekunden“, ab einer Stunde mit Stunden.
  static func spokenDuration(_ seconds: Int) -> String {
    let clamped = max(seconds, 0)
    let hours = clamped / 3600
    let minutes = (clamped % 3600) / 60
    let rest = clamped % 60
    var parts: [String] = []
    if hours > 0 { parts.append(hours == 1 ? "1 Stunde" : "\(hours) Stunden") }
    if hours > 0 || minutes > 0 { parts.append(minutes == 1 ? "1 Minute" : "\(minutes) Minuten") }
    parts.append(rest == 1 ? "1 Sekunde" : "\(rest) Sekunden")
    return parts.joined(separator: " ")
  }
}
