import Foundation

/// Stand des Widgets „Heute“ in der App Group. Er enthält nur den Plan-Text der nächsten Tage
/// und die Summen des ersten Tages, nie Konto, Token, Übungen, Gewichte oder Mahlzeiten. Die
/// App rundet jede Zahl schon wie in der Übersicht; hier entstehen nur Differenzen.
struct GainerTodaySnapshot: Codable, Equatable {
  struct Day: Codable, Equatable {
    /// Lokaler Kalendertag, `JJJJ-MM-TT`.
    let localDate: String
    let planText: String
  }

  static let currentSchemaVersion = 1
  static let defaultsKey = "gainer.extension.today.v1"
  static let maximumDays = 7

  let schemaVersion: Int
  let generation: Int
  let updatedAtUtcEpochMilliseconds: Int64
  /// Bei `false` sind `days` leer und alle Zahlen nil.
  let valuesVisible: Bool
  let days: [Day]
  var weekDone: Int? = nil
  var weekGoal: Int? = nil
  var energyTargetKcal: Int? = nil
  var energyEatenKcal: Int? = nil
  var proteinTargetGrams: Int? = nil
  /// Nil, wenn kein Eintrag des Tages sein Protein kennt.
  var proteinEatenGrams: Int? = nil
  /// Kennen alle Einträge ihr Protein? Sonst gibt es wie in der Übersicht keinen Rest.
  var proteinComplete: Bool? = nil

  var isValid: Bool {
    guard schemaVersion == Self.currentSchemaVersion, generation >= 0,
      updatedAtUtcEpochMilliseconds > 0
    else { return false }
    let numbers = [
      weekDone, weekGoal, energyTargetKcal, energyEatenKcal, proteinTargetGrams, proteinEatenGrams,
    ].compactMap { $0 }
    guard valuesVisible else {
      return days.isEmpty && numbers.isEmpty && proteinComplete == nil
    }
    return (1...Self.maximumDays).contains(days.count)
      && days.allSatisfy { Self.isLocalDate($0.localDate) && !$0.planText.isEmpty }
      && energyEatenKcal != nil
      && numbers.allSatisfy { $0 >= 0 }
  }

  /// Nil bei fehlenden, defekten oder unbekannten Daten.
  static func decode(_ data: Data?) -> GainerTodaySnapshot? {
    guard let data, let snapshot = try? JSONDecoder().decode(GainerTodaySnapshot.self, from: data),
      snapshot.isValid
    else { return nil }
    return snapshot
  }

  private static func isLocalDate(_ value: String) -> Bool {
    let parts = value.split(separator: "-", omittingEmptySubsequences: false)
    return parts.map(\.count) == [4, 2, 2]
      && parts.allSatisfy { $0.utf8.allSatisfy { (48...57).contains($0) } }
  }
}

/// Was das Widget zu einem Zeitpunkt zeigt.
enum GainerTodayContent: Equatable {
  /// Kein, ein unlesbarer oder ein abgelaufener Stand: nur „Gainer öffnen“.
  case openApp
  /// Der Nutzer hat die Werte ausgeblendet.
  case hidden
  /// Ein Folgetag ohne neue Daten: nur der Plan, keine Zahlen des Vortags.
  case plan(GainerTodayPlan)
  case today(GainerTodayPlan, GainerTodayValues)

  static let openAppText = "Gainer öffnen"
  static let hiddenText = "Werte ausgeblendet"

  /// Feste Beispielwerte für Galerie und Platzhalter, nie echte Daten.
  static let sample = GainerTodayContent.today(
    GainerTodayPlan(text: "Beine"),
    GainerTodayValues(
      weekDone: 2, weekGoal: 4,
      energyTargetKcal: 2_400, energyEatenKcal: 2_120,
      proteinTargetGrams: 180, proteinEatenGrams: 140, proteinComplete: true
    )
  )

  /// Wählt den Tag nach dem lokalen Kalender. Vor dem ersten Tag (zurückgestellte Uhr) und nach
  /// dem letzten gilt der Stand nicht.
  static func at(
    _ date: Date, snapshot: GainerTodaySnapshot?, timeZone: TimeZone = .current
  ) -> GainerTodayContent {
    guard let snapshot else { return .openApp }
    guard snapshot.valuesVisible else { return .hidden }
    let today = localDate(of: date, timeZone: timeZone)
    guard let index = snapshot.days.firstIndex(where: { $0.localDate == today }) else {
      return .openApp
    }
    let plan = GainerTodayPlan(text: snapshot.days[index].planText)
    guard index == 0, let eaten = snapshot.energyEatenKcal else { return .plan(plan) }
    return .today(
      plan,
      GainerTodayValues(
        weekDone: snapshot.weekDone, weekGoal: snapshot.weekGoal,
        energyTargetKcal: snapshot.energyTargetKcal, energyEatenKcal: eaten,
        proteinTargetGrams: snapshot.proteinTargetGrams,
        proteinEatenGrams: snapshot.proteinEatenGrams,
        proteinComplete: snapshot.proteinComplete ?? false
      )
    )
  }

  /// Jetzt und jede folgende lokale Mitternacht, bis der Stand abgelaufen ist.
  static func timeline(
    from now: Date, snapshot: GainerTodaySnapshot?, timeZone: TimeZone = .current
  ) -> [(date: Date, content: GainerTodayContent)] {
    var entries = [(date: now, content: at(now, snapshot: snapshot, timeZone: timeZone))]
    var date = now
    while entries.count <= GainerTodaySnapshot.maximumDays {
      switch entries[entries.count - 1].content {
      case .openApp, .hidden: return entries
      case .plan, .today: break
      }
      date = nextMidnight(after: date, timeZone: timeZone)
      entries.append((date: date, content: at(date, snapshot: snapshot, timeZone: timeZone)))
    }
    return entries
  }

  static func nextMidnight(after date: Date, timeZone: TimeZone = .current) -> Date {
    let calendar = gregorian(timeZone)
    let start = calendar.startOfDay(for: date)
    // `startOfDay` auch danach: In manchen Zonen beginnt ein Tag der Zeitumstellung um 1 Uhr.
    guard let next = calendar.date(byAdding: .day, value: 1, to: start) else {
      return date.addingTimeInterval(24 * 60 * 60)
    }
    return calendar.startOfDay(for: next)
  }

  /// Immer gregorianisch wie in der App, auch wenn das iPhone einen anderen Kalender nutzt.
  private static func gregorian(_ timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }

  private static func localDate(of date: Date, timeZone: TimeZone) -> String {
    let parts = gregorian(timeZone).dateComponents([.year, .month, .day], from: date)
    return [
      GainerTodayFormat.padded(parts.year ?? 0, to: 4),
      GainerTodayFormat.padded(parts.month ?? 0, to: 2),
      GainerTodayFormat.padded(parts.day ?? 0, to: 2),
    ].joined(separator: "-")
  }

  /// Text für VoiceOver; die Woche nur, wo sie auch zu sehen ist.
  func accessibilityLabel(includingWeek: Bool) -> String {
    switch self {
    case .openApp: return Self.openAppText
    case .hidden: return "\(Self.hiddenText). \(Self.openAppText)"
    case .plan(let plan): return "\(plan.spoken)."
    case .today(let plan, let values):
      let week = includingWeek ? values.spokenWeek : nil
      return (["\(plan.spoken).", values.spoken] + [week].compactMap { $0 }).joined(separator: " ")
    }
  }
}

struct GainerTodayPlan: Equatable {
  /// „Beine“, „Beine · erledigt“, „Ruhetag“, „Als Nächstes: Beine“ …
  let text: String

  /// „Heute: Beine“; „Als Nächstes: Beine“ steht für sich.
  var line: String { text.hasPrefix("Als Nächstes") ? text : "Heute: \(text)" }

  var spoken: String { line.replacingOccurrences(of: " · ", with: ", ") }
}

/// Zahlen von heute mit ihren Texten.
struct GainerTodayValues: Equatable {
  let weekDone: Int?
  let weekGoal: Int?
  let energyTargetKcal: Int?
  let energyEatenKcal: Int
  let proteinTargetGrams: Int?
  let proteinEatenGrams: Int?
  let proteinComplete: Bool

  /// Ziel minus gegessen; nil ohne Ziel.
  private var energyLeft: Int? { energyTargetKcal.map { $0 - energyEatenKcal } }

  var energyExceeded: Bool { (energyLeft ?? 0) < 0 }

  /// „280“; ohne Ziel die gegessene Menge.
  var energyValue: String { GainerTodayFormat.number(abs(energyLeft ?? energyEatenKcal)) }

  /// „kcal übrig“, „kcal über Ziel“ oder „kcal gegessen“.
  var energyUnit: String { "kcal \(energyState)" }

  /// „280 kcal übrig“
  var energyLine: String { "\(energyValue) \(energyUnit)" }

  private var energyState: String {
    guard energyTargetKcal != nil else { return "gegessen" }
    return energyExceeded ? "über Ziel" : "übrig"
  }

  /// Füllung des Kalorienbogens; über dem Ziel voll, ohne Ziel leer.
  var energyFraction: Double {
    Self.fraction(energyEatenKcal, of: energyTargetKcal)
  }

  /// „Woche 2 / 4“; nil ohne Wochenziel.
  var weekLine: String? {
    guard let weekDone, let weekGoal else { return nil }
    return "Woche \(weekDone) / \(weekGoal)"
  }

  /// „Protein 140 / 180 g“, ohne Ziel „Protein 140 g“.
  var proteinLine: String {
    guard let proteinEatenGrams else { return "Protein nicht erfasst" }
    let eaten = GainerTodayFormat.number(proteinEatenGrams)
    guard let proteinTargetGrams else { return "Protein \(eaten) g" }
    return "Protein \(eaten) / \(GainerTodayFormat.number(proteinTargetGrams)) g"
  }

  /// „Protein 40 g offen“ oder „Protein erreicht“; ohne verlässlichen Rest wie `proteinLine`.
  var proteinRest: String {
    guard proteinComplete, let proteinEatenGrams, let proteinTargetGrams else { return proteinLine }
    let left = proteinTargetGrams - proteinEatenGrams
    return left > 0 ? "Protein \(GainerTodayFormat.number(left)) g offen" : "Protein erreicht"
  }

  /// Füllung des Proteinbalkens; nil ohne Ziel oder ohne erfasstes Protein.
  var proteinFraction: Double? {
    guard let proteinEatenGrams, proteinTargetGrams != nil else { return nil }
    return Self.fraction(proteinEatenGrams, of: proteinTargetGrams)
  }

  var spoken: String { "\(energyValue) Kilokalorien \(energyState). \(spokenProtein)." }

  var spokenWeek: String? {
    guard let weekDone, let weekGoal else { return nil }
    return "Woche \(weekDone) von \(weekGoal)."
  }

  private var spokenProtein: String {
    guard let proteinEatenGrams else { return proteinLine }
    let eaten = GainerTodayFormat.number(proteinEatenGrams)
    guard let proteinTargetGrams else { return "Protein \(eaten) Gramm" }
    return "Protein \(eaten) von \(GainerTodayFormat.number(proteinTargetGrams)) Gramm"
  }

  private static func fraction(_ value: Int, of target: Int?) -> Double {
    guard let target else { return 0 }
    if value > target { return 1 }
    return target > 0 ? Double(value) / Double(target) : 0
  }
}

private enum GainerTodayFormat {
  /// Ganze Zahl mit Tausenderpunkt wie in der App, unabhängig von der Region des iPhones.
  static func number(_ value: Int) -> String {
    var digits = String(abs(value))
    var groups: [String] = []
    while digits.count > 3 {
      groups.insert(String(digits.suffix(3)), at: 0)
      digits.removeLast(3)
    }
    groups.insert(digits, at: 0)
    return (value < 0 ? "-" : "") + groups.joined(separator: ".")
  }

  static func padded(_ value: Int, to width: Int) -> String {
    let digits = String(value)
    return String(repeating: "0", count: max(0, width - digits.count)) + digits
  }
}
