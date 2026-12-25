import Foundation

/// Werte, die „Satz erledigt“ an das iPhone sendet (#832).
struct GainerWatchSetValues: Equatable {
  var weightKg: Double?
  var repetitions: Int?
  var durationSeconds: Int?
  var distanceMeters: Int?
  /// Zeitpunkt der letzten Drehung; nil ohne Drehung.
  var editedAtMs: Int64?
}

/// Werte-Eingabe der Uhr für den nächsten offenen Satz (#832): Startwerte vom iPhone, Fokus,
/// Schritte und Grenzen der Krone, Hinweise, Formatierung und die Regel „Letzte Änderung gilt“.
/// Reine Logik ohne SwiftUI, damit `WatchTests` jede Regel prüfen kann. Die Uhr hält den
/// Entwurf nur im Arbeitsspeicher.
struct GainerWatchSetDraft: Equatable {
  enum Kind: String {
    case strength
    case bodyweightLoaded
    case bodyweightOnly
    case assisted
    /// Auf Zeit, auf Zeit mit Gewicht und Tragen (#1189).
    case duration
    case durationLoaded
    case carry
  }

  enum Unit: String {
    case kg
    case lbs
  }

  enum Field: Hashable {
    case weight
    case repetitions
    case duration
    case distance
  }

  /// Skala eines Feldes in Anzeigeeinheit: eine Raste der Krone ist ein `step`.
  struct Scale: Equatable {
    let step: Double
    let minimum: Double
    let maximum: Double
  }

  /// Grenzhinweis, der bis `until` statt „zuletzt …“ steht.
  struct Hint: Equatable {
    let text: String
    let until: Date
  }

  /// Folge einer Drehung für die Krone der View.
  struct Turn: Equatable {
    /// Rohwert, auf den die Krone zurückgesetzt wird (Grenze, erste Raste, VoiceOver); nil =
    /// sie läuft weiter.
    var resetCrown: Double?
    /// Neu gesetzter Grenzhinweis zum Ansagen; nil ohne.
    var hint: String?
  }

  /// Wer die Krone hat. Die View spiegelt `field` in `@FocusState`. Maßgeblich ist dieser Wert
  /// und nicht allein der Fokus von watchOS, der beim Antippen schon vor der Geste wechseln kann.
  struct CrownFocus: Equatable {
    /// Feld mit der Krone; nil = die Krone scrollt.
    private(set) var field: Field?
    /// Bedienungshilfen-Größe: Felder untereinander, zu Beginn scrollt die Krone.
    let stacked: Bool

    init(initial: Field?, stacked: Bool) {
      self.stacked = stacked
      field = stacked ? nil : initial
    }

    /// Antippen gibt dem Feld die Krone. In Bedienungshilfen-Größen gibt erneutes Antippen sie
    /// dem Scrollen zurück, aber nur, wenn das Feld sie laut watchOS (`current`) auch hat;
    /// sonst holt das Antippen eine verlorene Krone zurück.
    mutating func tap(_ tapped: Field, current: Field?) {
      field = stacked && field == tapped && current == tapped ? nil : tapped
    }
  }

  /// Wie `poundsPerKilogram` am iPhone.
  static let poundsPerKilogram = 2.20462
  static let maxWeightKg = 10_000.0
  /// 10 000 kg in ganzen Pfund, abgerundet, damit das iPhone den Wert annimmt.
  static let maxWeightPounds = 22_046.0
  static let maxRepetitions = 10_000
  static let maxDurationSeconds = 7_200
  static let maxDistanceMeters = 10_000
  static let hintSeconds: TimeInterval = 2
  static let withCrownLine = "Mit Krone einstellen"

  let setId: String
  let kind: Kind
  let unit: Unit
  private(set) var weightKg: Double?
  private(set) var repetitions: Int?
  private(set) var durationSeconds: Int?
  private(set) var distanceMeters: Int?
  /// Zeit der letzten Drehung; nil, solange die Werte die des iPhones sind.
  private(set) var editedAt: Date?
  /// Werte vom letzten Mal, etwa „80 × 8“; nil ohne Vorwert.
  private(set) var previousText: String?
  private(set) var hint: Hint?
  /// Zählt Übernahmen vom iPhone, damit die Krone ihren Rohwert neu setzt.
  private(set) var revision = 0

  /// Entwurf aus den Startwerten des iPhones; nil bei unbekannter Übungsart oder Einheit.
  init?(setId: String, input: GainerWatchSetInput) {
    guard let kind = Kind(rawValue: input.exerciseKind), let unit = Unit(rawValue: input.weightUnit)
    else { return nil }
    self.setId = setId
    self.kind = kind
    self.unit = unit
    previousText = input.previousText
    takeValues(of: input)
  }

  /// Übernahmeregel: Ein neuer Satz beginnt mit den Startwerten des iPhones. Ohne eigene
  /// Drehung folgt der Entwurf jedem neuen iPhone-Wert; mit Drehung nur, wenn das iPhone die
  /// Werte zur selben Zeit oder später geändert hat. Ohne `setInput` gibt es keinen Entwurf.
  static func adopting(_ current: GainerWatchSetDraft?, state: GainerWatchState)
    -> GainerWatchSetDraft?
  {
    guard state.kind == .strength, let setId = state.setId, let input = state.setInput,
      var next = GainerWatchSetDraft(setId: setId, input: input)
    else { return nil }
    guard let current, current.setId == setId, current.kind == next.kind else { return next }
    next.hint = current.hint
    next.revision = current.revision
    if let editedAt = current.editedAt,
      input.valuesChangedAtMs.map({ date($0) < editedAt }) ?? true
    {
      next.weightKg = current.weightKg
      next.repetitions = current.repetitions
      next.durationSeconds = current.durationSeconds
      next.distanceMeters = current.distanceMeters
      next.editedAt = editedAt
    }
    if next.fields.map(next.value) != current.fields.map(current.value)
      || next.unit != current.unit
    {
      next.revision += 1
    }
    return next
  }

  // MARK: - Felder

  /// Felder in Anzeigereihenfolge: Gewicht, wenn die Übungsart es hat, dann ein Maß.
  var fields: [Field] { hasWeight ? [.weight, measure] : [measure] }

  var hasWeight: Bool { kind != .bodyweightOnly && kind != .duration }

  /// Wiederholungen, Sekunden oder Meter. Beim Tragen passen auf die Uhr nur zwei Felder: Meter,
  /// außer der Satz hat bisher nur eine Zeit. Hat er beides, bleibt die Zeit unverändert erhalten.
  var measure: Field {
    switch kind {
    case .strength, .bodyweightLoaded, .bodyweightOnly, .assisted: return .repetitions
    case .duration, .durationLoaded: return .duration
    case .carry: return durationSeconds != nil && distanceMeters == nil ? .duration : .distance
    }
  }

  var isWeightRequired: Bool { kind == .strength || kind == .assisted || kind == .carry }

  /// Pflichtwerte der Übungsart stehen: das Maß mit mindestens 1, Gewicht bei Kraft,
  /// Unterstützung und Tragen.
  var isComplete: Bool {
    (value(measure) ?? 0) >= 1 && (!isWeightRequired || weightKg != nil)
  }

  /// Das Maß; fehlt ein Pflichtwert, der erste fehlende (Gewicht vor Maß).
  var initialFocus: Field { isWeightRequired && weightKg == nil ? .weight : measure }

  func scale(_ field: Field) -> Scale {
    switch field {
    case .weight:
      return unit == .kg
        ? Scale(step: 0.5, minimum: 0, maximum: Self.maxWeightKg)
        : Scale(step: 1, minimum: 0, maximum: Self.maxWeightPounds)
    case .repetitions:
      return Scale(step: 1, minimum: 1, maximum: Double(Self.maxRepetitions))
    case .duration:
      return Scale(step: 5, minimum: 5, maximum: Double(Self.maxDurationSeconds))
    case .distance:
      return Scale(step: 5, minimum: 5, maximum: Double(Self.maxDistanceMeters))
    }
  }

  /// Wert in Anzeigeeinheit; nil = „–“.
  func value(_ field: Field) -> Double? {
    switch field {
    case .weight: return weightKg.map { unit == .kg ? $0 : $0 * Self.poundsPerKilogram }
    case .repetitions: return repetitions.map(Double.init)
    case .duration: return durationSeconds.map(Double.init)
    case .distance: return distanceMeters.map(Double.init)
    }
  }

  /// Rohwert der Krone zu Beginn einer Drehung: der Wert, ohne Wert die Untergrenze.
  func crownStart(_ field: Field) -> Double { value(field) ?? scale(field).minimum }

  /// Was „Satz erledigt“ sendet; Übungen ohne Gewicht senden keines.
  var values: GainerWatchSetValues {
    GainerWatchSetValues(
      weightKg: hasWeight ? weightKg : nil, repetitions: repetitions,
      durationSeconds: durationSeconds, distanceMeters: distanceMeters,
      editedAtMs: editedAt.map { Int64(($0.timeIntervalSince1970 * 1000).rounded()) })
  }

  /// Grenzhinweis bis zu seinem Ende, sonst nil.
  func activeHint(at now: Date) -> Hint? {
    guard let hint, hint.until > now else { return nil }
    return hint
  }

  // MARK: - Krone

  /// Wendet den Rohwert `crown` der Krone an. Der Wert ändert sich, sobald die Krone die
  /// nächste Raste über oder unter ihm überschreitet; ein Wert zwischen zwei Stufen springt dabei
  /// auf die nächste Stufe in Drehrichtung. Ein leeres Feld bekommt mit der ersten Raste die
  /// Untergrenze. Jenseits einer Grenze bleibt der Wert dort; stand er schon dort, erscheint
  /// der Hinweis für 2 s.
  mutating func turn(_ field: Field, crown: Double, at now: Date) -> Turn {
    guard fields.contains(field), crown.isFinite else { return Turn() }
    let scale = scale(field)
    guard let target = Self.detent(crown, from: crownStart(field), step: scale.step) else {
      return Turn()
    }
    guard let current = value(field) else {
      set(field, scale.minimum, at: now)
      return Turn(resetCrown: scale.minimum)
    }
    if target < scale.minimum || target > scale.maximum {
      let limit = target < scale.minimum ? scale.minimum : scale.maximum
      guard Self.same(current, limit) else {
        set(field, limit, at: now)
        return Turn(resetCrown: limit)
      }
      let text = limitText(field, atMaximum: limit == scale.maximum)
      hint = Hint(text: text, until: now.addingTimeInterval(Self.hintSeconds))
      return Turn(resetCrown: limit, hint: text)
    }
    if !Self.same(current, target) { set(field, target, at: now) }
    return Turn()
  }

  /// Eine Stufe nach oben (`direction` > 0) oder unten, etwa für VoiceOver; die Krone setzt
  /// danach beim neuen Wert an.
  mutating func step(_ field: Field, by direction: Int, at now: Date) -> Turn {
    guard fields.contains(field), direction != 0 else { return Turn() }
    let step = scale(field).step
    let steps = Self.gridSteps(crownStart(field), step: step)
    let crown =
      direction > 0 ? (steps.rounded(.down) + 1) * step : (steps.rounded(.up) - 1) * step
    var result = turn(field, crown: crown, at: now)
    result.resetCrown = crownStart(field)
    return result
  }

  /// Ziel der Krone für den Wert `value`: hat sie die nächste Stufe darüber erreicht, die
  /// letzte erreichte Stufe nach oben; hat sie die nächste darunter erreicht, die letzte nach
  /// unten; sonst nil. Die Lücke dazwischen verhindert ein Springen bei kleinen Rückwegen.
  static func detent(_ crown: Double, from value: Double, step: Double) -> Double? {
    let position = gridSteps(crown, step: step)
    let steps = gridSteps(value, step: step)
    if position >= steps.rounded(.down) + 1 { return position.rounded(.down) * step }
    if position <= steps.rounded(.up) - 1 { return position.rounded(.up) * step }
    return nil
  }

  private mutating func set(_ field: Field, _ value: Double, at now: Date) {
    switch field {
    case .weight: weightKg = unit == .kg ? value : value / Self.poundsPerKilogram
    case .repetitions: repetitions = Int(value.rounded())
    case .duration: durationSeconds = Int(value.rounded())
    case .distance: distanceMeters = Int(value.rounded())
    }
    editedAt = now
    hint = nil
  }

  private mutating func takeValues(of input: GainerWatchSetInput) {
    weightKg =
      hasWeight
      ? input.weightKg.flatMap { $0.isFinite && $0 >= 0 && $0 <= Self.maxWeightKg ? $0 : nil } : nil
    switch kind {
    case .strength, .bodyweightLoaded, .bodyweightOnly, .assisted:
      repetitions = input.repetitions.flatMap { (0...Self.maxRepetitions).contains($0) ? $0 : nil }
    case .duration, .durationLoaded:
      durationSeconds = Self.plausible(input.durationSeconds, max: Self.maxDurationSeconds)
    case .carry:
      durationSeconds = Self.plausible(input.durationSeconds, max: Self.maxDurationSeconds)
      distanceMeters = Self.plausible(input.distanceMeters, max: Self.maxDistanceMeters)
    }
  }

  /// Sekunden oder Meter von 1 bis `max`, sonst nil.
  static func plausible(_ value: Int?, max: Int) -> Int? {
    value.flatMap { (1...max).contains($0) ? $0 : nil }
  }

  // MARK: - Texte

  /// „Kg“, „Lbs“, „+Kg“, „Unterst. Kg“, „Wdh.“, „Sek.“ oder „Meter“ wie in der iPhone-Satzzeile.
  func label(_ field: Field) -> String {
    switch field {
    case .weight: return weightLabel
    case .repetitions: return "Wdh."
    case .duration: return "Sek."
    case .distance: return "Meter"
    }
  }

  private var weightLabel: String {
    let base = unit == .kg ? "Kg" : "Lbs"
    switch kind {
    case .assisted: return "Unterst. \(base)"
    case .bodyweightLoaded, .durationLoaded: return "+\(base)"
    case .strength, .bodyweightOnly, .duration, .carry: return base
    }
  }

  /// Wert wie im Feld am iPhone („82,5“, „176“) oder „–“.
  func text(_ field: Field) -> String { value(field).map(Self.format) ?? "–" }

  /// Gesprochene Beschriftung je Übungsart.
  func accessibilityLabel(_ field: Field) -> String {
    switch field {
    case .weight: break
    case .repetitions: return "Wiederholungen"
    case .duration: return "Sekunden"
    case .distance: return "Meter"
    }
    switch kind {
    case .assisted: return "Unterstützung"
    case .bodyweightLoaded, .durationLoaded: return "Zusatzgewicht"
    case .strength, .bodyweightOnly, .duration, .carry: return "Gewicht"
    }
  }

  /// „82,5 Kilogramm“, „176 Pfund“, „7“ oder „kein Wert“; Sekunden und Meter nennt schon die
  /// Beschriftung.
  func accessibilityValue(_ field: Field) -> String {
    guard let value = value(field) else { return "kein Wert" }
    guard field == .weight else { return Self.format(value) }
    return "\(Self.format(value)) \(unit == .kg ? "Kilogramm" : "Pfund")"
  }

  /// Zeile über den Feldern ohne Hinweis: „zuletzt 80 × 8“ oder „Mit Krone einstellen“.
  var previousLine: String { previousText.map { "zuletzt \($0)" } ?? Self.withCrownLine }

  func limitText(_ field: Field, atMaximum: Bool) -> String {
    let scale = scale(field)
    let bound = Self.format(atMaximum ? scale.maximum : scale.minimum)
    let prefix = atMaximum ? "Höchstens" : "Mindestens"
    switch field {
    case .weight: return "\(prefix) \(bound) \(unit == .kg ? "kg" : "lbs")"
    case .repetitions: return "\(prefix) \(bound) Wdh."
    case .duration: return "\(prefix) \(bound) s"
    case .distance: return "\(prefix) \(bound) m"
    }
  }

  /// Wie `formatWeight` am iPhone: höchstens zwei Nachkommastellen, Komma, ohne
  /// Tausenderpunkt.
  static func format(_ value: Double) -> String {
    var text = String(format: "%.2f", value)
    while text.hasSuffix("0") { text.removeLast() }
    if text.hasSuffix(".") { text.removeLast() }
    return text.replacingOccurrences(of: ".", with: ",")
  }

  // MARK: - Hilfen

  /// Position in Stufen; fast ganzzahlige Werte (Rundungsrest aus der Pfund-Umrechnung) zählen
  /// als ganze Stufe.
  private static func gridSteps(_ value: Double, step: Double) -> Double {
    let steps = value / step
    let whole = steps.rounded()
    return abs(steps - whole) < 1e-6 ? whole : steps
  }

  private static func same(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-6 }

  private static func date(_ milliseconds: Int64) -> Date {
    Date(timeIntervalSince1970: TimeInterval(milliseconds) / 1000)
  }
}
