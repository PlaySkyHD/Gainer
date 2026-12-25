import Foundation

/// Nächster offener Satz in der Trainings-Live-Aktivität mit den gezeigten Werten (#1188). Er
/// steht im Zustand der Live-Aktivität und überlebt so das Ende der App. Felder, Grenzen und
/// Beschriftung kommen aus `GainerWatchSetDraft`, damit Uhr und Sperrbildschirm gleich rechnen.
struct GainerLiveSetEntry: Codable, Hashable {
  typealias Field = GainerWatchSetDraft.Field

  static let weightStepKg = 2.5
  static let weightStepPounds = 5.0
  static let measureStep = 5.0

  let setId: String
  /// Startwerte vom iPhone, nach „−“ und „+“ die angepassten Werte.
  private(set) var input: GainerWatchSetInput
  /// Letzte Anpassung auf der Karte; nil, solange die Werte die des iPhones sind.
  private(set) var editedAtMs: Int64?

  init(setId: String, input: GainerWatchSetInput) {
    self.setId = setId
    self.input = input
  }

  /// Nil bei unbekannter Übungsart oder Einheit.
  var draft: GainerWatchSetDraft? { GainerWatchSetDraft(setId: setId, input: input) }

  /// „Satz erledigt“ gibt es nur mit Werten, die den Satz vollständig machen.
  var isComplete: Bool { draft?.isComplete ?? false }

  /// Was „Satz erledigt“ sendet.
  var values: GainerWatchSetValues? {
    guard let draft, draft.isComplete else { return nil }
    var values = draft.values
    values.editedAtMs = editedAtMs
    return values
  }

  /// Neuer Stand vom iPhone: Werte und Zeit einer Anpassung bleiben, wenn es derselbe Satz ist
  /// und das iPhone ihn seitdem nicht geändert hat („Letzte Änderung gilt“, gleiche Zeit gilt
  /// für das iPhone).
  func adopting(_ shown: GainerLiveSetEntry?) -> GainerLiveSetEntry {
    guard let shown, shown.setId == setId, shown.input.exerciseKind == input.exerciseKind,
      let edited = shown.editedAtMs, input.valuesChangedAtMs.map({ $0 < edited }) ?? true
    else { return self }
    var next = self
    next.input.weightKg = shown.input.weightKg
    next.input.repetitions = shown.input.repetitions
    next.input.durationSeconds = shown.input.durationSeconds
    next.input.distanceMeters = shown.input.distanceMeters
    next.editedAtMs = edited
    return next
  }

  /// Ein Schritt nach oben oder unten, innerhalb der Grenzen. Ein leeres Zusatzgewicht beginnt
  /// mit dem ersten Schritt nach oben. False, wenn sich nichts ändert.
  mutating func step(_ field: Field, up: Bool, at now: Date) -> Bool {
    guard let draft, draft.fields.contains(field) else { return false }
    let scale = draft.scale(field)
    let step = Self.step(field, unit: draft.unit)
    let next: Double
    if let current = draft.value(field) {
      guard up ? current < scale.maximum : current > scale.minimum else { return false }
      next = up ? min(current + step, scale.maximum) : max(current - step, scale.minimum)
    } else {
      guard up else { return false }
      next = step
    }
    set(field, next, unit: draft.unit)
    editedAtMs = Int64((now.timeIntervalSince1970 * 1000).rounded())
    return true
  }

  private static func step(_ field: Field, unit: GainerWatchSetDraft.Unit) -> Double {
    switch field {
    case .weight: return unit == .kg ? weightStepKg : weightStepPounds
    case .repetitions: return 1
    case .duration, .distance: return measureStep
    }
  }

  private mutating func set(_ field: Field, _ value: Double, unit: GainerWatchSetDraft.Unit) {
    switch field {
    case .weight:
      // Rundungsreste der Pfund-Umrechnung nicht mitnehmen.
      let shown = (value * 100).rounded() / 100
      input.weightKg = unit == .kg ? shown : shown / GainerWatchSetDraft.poundsPerKilogram
    case .repetitions: input.repetitions = Int(value.rounded())
    case .duration: input.durationSeconds = Int(value.rounded())
    case .distance: input.distanceMeters = Int(value.rounded())
    }
  }

  // MARK: - VoiceOver

  /// „Gewicht verringern, 80 Kilogramm“.
  static func stepLabel(_ draft: GainerWatchSetDraft, _ field: Field, up: Bool) -> String {
    let action = up ? "erhöhen" : "verringern"
    return "\(draft.accessibilityLabel(field)) \(action), \(draft.accessibilityValue(field))"
  }

  /// „Satz 2 von 4 erledigt, Bankdrücken, 80 Kilogramm, 8 Wiederholungen“.
  static func doneLabel(
    _ draft: GainerWatchSetDraft, exercise: String, position: Int, count: Int
  ) -> String {
    let values = draft.fields.filter { draft.value($0) != nil }.map { field -> String in
      let value = draft.accessibilityValue(field)
      return field == .weight ? value : "\(value) \(draft.accessibilityLabel(field))"
    }
    return (["Satz \(position) von \(count) erledigt", exercise] + values).joined(separator: ", ")
  }
}
