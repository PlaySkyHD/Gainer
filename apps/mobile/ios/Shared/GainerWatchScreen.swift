import Foundation

/// Was die Uhr zu einem Zustand des iPhones zeigt (#821): eine Hauptseite mit Titel, groß der
/// Hauptinfo, höchstens einer Hauptaktion und einer Fußzeile, dazu eine Steuerseite mit den
/// seltenen Aktionen. Reine Funktion ohne SwiftUI, damit `WatchTests` jeden Zustand prüfen kann;
/// die Views der Uhr zeichnen nur, was sie liefert.
struct GainerWatchScreen: Equatable {
  /// Aktion eines Knopfs; die Watch-App setzt sie in einen Befehl an das iPhone um.
  enum Action: Equatable {
    case completeSet(setId: String)
    case adjustRest(deltaSeconds: Int)
    case endRest
    case end
    case pause
    case resume
    /// Beendet nur die Sitzung der Uhr, wenn das iPhone nicht erreichbar ist.
    case closeOnWatch

    /// Braucht ein erreichbares iPhone.
    var needsPhone: Bool { self != .closeOnWatch }
  }

  struct Control: Equatable {
    let action: Action
    let title: String
    var systemImage: String?
    var isDestructive = false
    var isEnabled = true
    /// Gesprochener Text, falls er vom Titel abweicht.
    var accessibilityLabel: String?
  }

  /// Satzpunkte der aktuellen Übung: erledigte gefüllt, der offene umrandet.
  struct SetDots: Equatable {
    let done: [Bool]
    /// Index des offenen Satzes, 0-basiert.
    let current: Int
    let accessibilityLabel: String
  }

  /// Zonenband aus den Zonen der Einheit; die aktuelle Zone ist markiert.
  struct ZoneBand: Equatable {
    /// Nummern der Zonen in aufsteigender Reihenfolge, meist 1–5.
    let zones: [Int]
    /// Markierte Zone; nil ohne Puls oder unter der ersten Zone.
    let current: Int?
    /// „Zone 3“ oder „Kein Signal“; nil bei Puls unter der ersten Zone.
    let label: String?
    let heartRate: Int?
    let accessibilityLabel: String
  }

  /// Wertfeld der Kronen-Eingabe (#832).
  struct ValueField: Equatable {
    let field: GainerWatchSetDraft.Field
    /// „Kg“, „Lbs“, „+Kg“, „Unterst. Kg“, „Wdh.“, „Sek.“ oder „Meter“.
    let label: String
    /// Wert wie im Feld am iPhone („82,5“) oder „–“.
    let value: String
    /// „Gewicht“, „Zusatzgewicht“, „Unterstützung“, „Wiederholungen“, „Sekunden“ oder „Meter“.
    let accessibilityLabel: String
    /// „82,5 Kilogramm“, „176 Pfund“, „7“ oder „kein Wert“; Sekunden und Meter nennt schon die
    /// Beschriftung.
    let accessibilityValue: String
    /// Rasten der Krone in Anzeigeeinheit.
    let scale: GainerWatchSetDraft.Scale
    /// Rohwert der Krone, wenn sie auf das Feld kommt.
    let crownStart: Double
  }

  /// Offener Satz mit Wertfeldern für die Krone (#832).
  struct SetEntry: Equatable {
    let setId: String
    /// Wechselt mit Satz, Übungsart, Einheit und jeder Übernahme vom iPhone; dann setzt die
    /// Krone ihren Rohwert neu, nicht aber bei eigenen Drehungen.
    let inputId: String
    /// Feld mit der Krone zu Beginn (in Bedienungshilfen-Größen erst nach Antippen).
    let initialFocus: GainerWatchSetDraft.Field
    let fields: [ValueField]
    /// Grenzhinweis, „zuletzt …“ oder „Mit Krone einstellen“.
    let line: String
    let lineIsHint: Bool
  }

  enum Main: Equatable {
    /// Offener Satz: Satzpunkte (nil bei einem iPhone vor #821), Positionszeile, kleine
    /// Zeile über dem Hauptwert, Hauptwert und Hinweis darunter.
    case set(dots: SetDots?, position: String?, caption: String?, value: String, hint: String?)
    /// Offener Satz mit Kronen-Eingabe (#832): Satzpunkte, Positionszeile und Wertfelder.
    case setEntry(dots: SetDots?, position: String?, entry: SetEntry)
    /// Pausentimer: läuft bis `endsAt` oder steht bei `remainingSeconds`.
    case rest(endsAt: Date?, remainingSeconds: Int?, nextLabel: String, nextDetail: String?)
    /// Alle Sätze erledigt; Dauer seit `since`.
    case allSetsDone(since: Date?)
    case noExercise
    /// Aktive Dauer laufend ab `since` oder stehend bei `pausedSeconds`.
    case cardio(since: Date?, pausedSeconds: Int?, band: ZoneBand)
    /// Puls groß mit einer Zeile darunter; in der Erholung mit Countdown bis `countdownTo`.
    case heartRate(bpm: Int?, detail: String?, countdownTo: Date?)
  }

  struct FooterItem: Equatable {
    var systemImage: String?
    let text: String
  }

  struct Footer: Equatable {
    let items: [FooterItem]
    let accessibilityLabel: String
  }

  /// Wechselt mit Art und Session-ID; dann springt die Uhr auf die Hauptseite.
  let id: String
  /// Titel der Kopfzeile oder die Statuszeile „iPhone nicht erreichbar“.
  let title: String
  let isStatus: Bool
  /// Ersetzt die Statuszeile den Titel (Übung, Sportart oder Zustand), steht er hier, damit der
  /// letzte bekannte Stand erkennbar bleibt.
  let subtitle: String?
  let main: Main
  let primary: Control?
  /// „−15 s“ und „+15 s“ während einer Pause.
  let adjustments: [Control]
  /// Steuerseite; leer = keine Steuerseite.
  let controls: [Control]
  let controlsNote: String?
  let footer: Footer?
  /// Nächster Zeitpunkt, zu dem sich die Anzeige ohne neuen Zustand ändert (Ende der Pause).
  let refreshAt: Date?
}

extension GainerWatchScreen {
  /// Dauer der Erholung wie `CardioRecovery.duration` am iPhone.
  static let recoverySeconds: TimeInterval = 60
  static let restStepSeconds = 15
  static let unreachableTitle = "iPhone nicht erreichbar"
  static let localCloseNote =
    "Beendet nur die Pulsmessung der Uhr. Die Einheit auf dem iPhone läuft weiter."
  static let cardioEndNote = "Ab 1 Minute wird gespeichert."
  static let enterOnPhoneHint = "Werte am iPhone eintragen"

  /// Anzeige für [state]; nil im Leerlauf, der unverändert bleibt. [heartRate] ist der Puls der
  /// Uhr, [workoutRunning] ihre Workout-Sitzung, [setDraft] die Werte-Eingabe der Uhr (#832).
  static func make(
    state: GainerWatchState, phoneReachable: Bool, workoutRunning: Bool, heartRate: Int?,
    now: Date, setDraft: GainerWatchSetDraft? = nil
  ) -> GainerWatchScreen? {
    var draft: Draft
    switch state.kind {
    case .idle: return nil
    case .strength:
      draft = strength(state, heartRate: heartRate, now: now, setDraft: setDraft)
    case .cardio: draft = cardio(state, heartRate: heartRate)
    case .recovery: draft = recovery(state, heartRate: heartRate, now: now)
    case .measurement:
      draft = Draft(
        title: state.title ?? "Ruhemessung",
        main: .heartRate(bpm: heartRate, detail: "Ruhig sitzen bleiben.", countdownTo: nil))
    }
    if state.offersLocalClose(phoneReachable: phoneReachable, workoutRunning: workoutRunning) {
      // Die iPhone-Aktionen bleiben deaktiviert an ihrem Platz; darunter kommt der lokale Ausweg.
      draft.controls.append(
        Control(
          action: .closeOnWatch, title: "Auf der Uhr beenden", systemImage: "applewatch.slash",
          isDestructive: true))
      draft.controlsNote = localCloseNote
    }
    let enable = { (control: Control) -> Control in
      var control = control
      control.isEnabled = control.isEnabled && (phoneReachable || !control.action.needsPhone)
      return control
    }
    return GainerWatchScreen(
      id: "\(state.kind.rawValue):\(state.sessionId ?? "")",
      title: phoneReachable ? draft.title : unreachableTitle,
      isStatus: !phoneReachable,
      subtitle: phoneReachable ? nil : draft.title,
      main: draft.main,
      primary: draft.primary.map(enable),
      adjustments: draft.adjustments.map(enable),
      controls: draft.controls.map(enable),
      controlsNote: draft.controls.isEmpty ? nil : draft.controlsNote,
      footer: draft.footer,
      refreshAt: draft.refreshAt)
  }

  private struct Draft {
    var title: String
    var main: Main
    var primary: Control?
    var adjustments: [Control] = []
    var controls: [Control] = []
    var controlsNote: String?
    var footer: Footer?
    var refreshAt: Date?
  }

  // MARK: - Krafttraining

  private static func strength(
    _ state: GainerWatchState, heartRate: Int?, now: Date, setDraft: GainerWatchSetDraft?
  ) -> Draft {
    let endTraining = Control(
      action: .end, title: "Training beenden", systemImage: "xmark", isDestructive: true)
    var draft = Draft(
      title: state.title ?? "Training",
      main: .heartRate(bpm: heartRate, detail: nil, countdownTo: nil),
      controls: [endTraining],
      footer: footer(heartRate: heartRate, energyKcal: state.activeEnergyKcal, distanceMeters: nil))
    // Ohne offenen Satz gibt es keine Pause, auf die zu warten wäre; das Ende hat Vorrang.
    if state.hasSets == false {
      draft.main = .noExercise
      return draft
    }
    if state.allSetsDone == true {
      draft.main = .allSetsDone(since: state.startedAtMs.map { date($0) })
      draft.primary = Control(
        action: .end, title: "Training beenden", systemImage: "flag.checkered")
      return draft
    }
    if let rest = restMain(state, now: now) {
      draft.title = "Pause"
      draft.main = rest.main
      draft.refreshAt = rest.endsAt
      if state.acceptsRestCommands {
        draft.adjustments = [
          Control(
            action: .adjustRest(deltaSeconds: -restStepSeconds), title: "−15 s",
            accessibilityLabel: "15 Sekunden weniger"),
          Control(
            action: .adjustRest(deltaSeconds: restStepSeconds), title: "+15 s",
            accessibilityLabel: "15 Sekunden mehr"),
        ]
        draft.controls = [
          Control(action: .endRest, title: "Pause beenden", systemImage: "forward.end.fill"),
          endTraining,
        ]
      }
      return draft
    }
    guard let setId = state.setId else { return draft }
    draft.title = state.exerciseName ?? draft.title
    // Mit Werte-Eingabe des iPhones zeigt „Satz bereit“ die Wertfelder (#832).
    if let setDraft, setDraft.setId == setId, state.setInput != nil {
      let hint = setDraft.activeHint(at: now)
      draft.main = .setEntry(
        dots: setDots(state), position: Self.position(state),
        entry: setEntry(setDraft, hint: hint?.text))
      draft.primary = Control(
        action: .completeSet(setId: setId), title: "Satz erledigt", systemImage: "checkmark",
        isEnabled: setDraft.isComplete)
      draft.refreshAt = hint?.until
      return draft
    }
    draft.main = openSet(state)
    if state.canCompleteSet {
      draft.primary = Control(
        action: .completeSet(setId: setId), title: "Satz erledigt", systemImage: "checkmark")
    }
    return draft
  }

  private static func openSet(_ state: GainerWatchState) -> Main {
    let dots = setDots(state)
    let position = Self.position(state)
    if let target = state.targetText {
      return .set(
        dots: dots, position: position, caption: "Ziel", value: target,
        hint: state.canCompleteSet ? nil : enterOnPhoneHint)
    }
    let value = state.setPosition.map { "Satz \($0)" } ?? state.setLabel ?? "Satz"
    return .set(dots: dots, position: position, caption: nil, value: value, hint: enterOnPhoneHint)
  }

  /// „Aufwärmen“, „Satz 3/4“ oder bei einem iPhone vor #821 „Satz 3 von 4“.
  private static func position(_ state: GainerWatchState) -> String? {
    state.isWarmup == true ? "Aufwärmen" : (positionText(state) ?? state.setLabel)
  }

  /// Wertfelder, Fokus-Start und Zeile über den Feldern aus der Werte-Eingabe.
  private static func setEntry(_ setDraft: GainerWatchSetDraft, hint: String?) -> SetEntry {
    let fields = setDraft.fields.map { field in
      ValueField(
        field: field, label: setDraft.label(field), value: setDraft.text(field),
        accessibilityLabel: setDraft.accessibilityLabel(field),
        accessibilityValue: setDraft.accessibilityValue(field), scale: setDraft.scale(field),
        crownStart: setDraft.crownStart(field))
    }
    return SetEntry(
      setId: setDraft.setId,
      inputId:
        "\(setDraft.setId):\(setDraft.kind.rawValue):\(setDraft.unit.rawValue):\(setDraft.revision)",
      initialFocus: setDraft.initialFocus, fields: fields, line: hint ?? setDraft.previousLine,
      lineIsHint: hint != nil)
  }

  /// Laufender oder stehender Pausentimer mit dem, was danach kommt.
  private static func restMain(_ state: GainerWatchState, now: Date) -> (main: Main, endsAt: Date?)? {
    let endsAt = state.restEndsAtMs.map { date($0) }.flatMap { $0 > now ? $0 : nil }
    let remaining = endsAt == nil ? state.restRemainingSeconds.map { max($0, 0) } : nil
    guard endsAt != nil || remaining != nil else { return nil }
    let next: (label: String, detail: String?)
    if state.nextIsNewExercise == true {
      let detail = [state.exerciseName, state.targetText].compactMap { $0 }.joined(separator: " · ")
      next = ("Nächste Übung", detail.isEmpty ? nil : detail)
    } else {
      next = ("Nächster Satz", state.setId == nil ? nil : (state.targetText ?? positionText(state)))
    }
    return (
      .rest(endsAt: endsAt, remainingSeconds: remaining, nextLabel: next.label, nextDetail: next.detail),
      endsAt
    )
  }

  /// „Satz 3/4“; nil ohne gültige Position.
  private static func positionText(_ state: GainerWatchState) -> String? {
    guard let position = state.setPosition, let count = state.setCount, count > 0,
      (1...count).contains(position)
    else { return nil }
    return "Satz \(position)/\(count)"
  }

  private static func setDots(_ state: GainerWatchState) -> SetDots? {
    guard let position = state.setPosition, let count = state.setCount, let done = state.setsDone,
      count > 0, (1...count).contains(position), done.count == count
    else { return nil }
    let finished = done.filter { $0 }.count
    let spoken = "Satz \(position) von \(count), \(finished) erledigt"
    return SetDots(
      done: done, current: position - 1,
      accessibilityLabel: state.isWarmup == true ? "Aufwärmen, \(spoken)" : spoken)
  }

  // MARK: - Cardio

  private static func cardio(_ state: GainerWatchState, heartRate: Int?) -> Draft {
    let band = zoneBand(state, heartRate: heartRate)
    var draft = Draft(
      title: state.title ?? "Cardio",
      main: .cardio(since: state.timerStart, pausedSeconds: nil, band: band),
      controlsNote: cardioEndNote,
      footer: footer(
        heartRate: heartRate, energyKcal: state.activeEnergyKcal,
        distanceMeters: state.distanceMeters))
    let resume = Control(action: .resume, title: "Fortsetzen", systemImage: "play.fill")
    if let paused = state.pausedElapsedSeconds {
      draft.main = .cardio(since: nil, pausedSeconds: paused, band: band)
      draft.primary = resume
    }
    let end = Control(action: .end, title: "Beenden", systemImage: "xmark", isDestructive: true)
    if state.offersPause {
      let toggle =
        state.isPaused ? resume : Control(action: .pause, title: "Pause", systemImage: "pause.fill")
      draft.controls = [toggle, end]
    } else {
      draft.controls = [end]
    }
    return draft
  }

  private static func zoneBand(_ state: GainerWatchState, heartRate: Int?) -> ZoneBand {
    let zones = state.zones.map(\.number).sorted()
    guard let heartRate else {
      return ZoneBand(
        zones: zones, current: nil, label: "Kein Signal", heartRate: nil,
        accessibilityLabel: "Kein Signal")
    }
    let zone = state.zone(for: heartRate)
    return ZoneBand(
      zones: zones, current: zone, label: zone.map { "Zone \($0)" }, heartRate: heartRate,
      accessibilityLabel: zone.map { "Zone \($0), Puls \(heartRate)" } ?? "Puls \(heartRate)")
  }

  // MARK: - Erholung

  private static func recovery(_ state: GainerWatchState, heartRate: Int?, now: Date) -> Draft {
    let end = state.startedAtMs.map { date($0).addingTimeInterval(recoverySeconds) }
    return Draft(
      title: state.title ?? "Erholung",
      main: .heartRate(
        bpm: heartRate, detail: "Ruhig bleiben", countdownTo: end.flatMap { $0 > now ? $0 : nil }))
  }

  // MARK: - Fußzeile und Zahlen

  /// Distanz statt Puls, falls vorhanden; dazu die Energie. Ohne Uhrwerte nur der Puls.
  static func footer(heartRate: Int?, energyKcal: Double?, distanceMeters: Double?) -> Footer {
    var items: [FooterItem] = []
    var spoken: [String] = []
    if let distance = distanceMeters.flatMap(kilometers) {
      items.append(FooterItem(systemImage: "location.fill", text: "\(distance) km"))
      spoken.append("\(distance) Kilometer")
    } else {
      items.append(FooterItem(systemImage: "heart.fill", text: heartRate.map(String.init) ?? "–"))
      spoken.append(heartRate.map { "Puls \($0)" } ?? "Kein Puls")
    }
    if let energyKcal, energyKcal.isFinite, energyKcal >= 0 {
      let kcal = grouped(Int(energyKcal.rounded()))
      items.append(FooterItem(text: "\(kcal) kcal"))
      spoken.append("\(kcal) Kilokalorien")
    }
    return Footer(items: items, accessibilityLabel: spoken.joined(separator: ", "))
  }

  /// „3,42“ für 3 420 m, „3,4“ für 3 400 m; nil unter 5 m oder ohne gültigen Wert.
  static func kilometers(_ meters: Double) -> String? {
    guard meters.isFinite, meters >= 0 else { return nil }
    let hundredths = Int((meters / 10).rounded())
    guard hundredths > 0 else { return nil }
    let whole = grouped(hundredths / 100)
    let fraction = hundredths % 100
    if fraction == 0 { return whole }
    if fraction % 10 == 0 { return "\(whole),\(fraction / 10)" }
    return whole + "," + (fraction < 10 ? "0\(fraction)" : "\(fraction)")
  }

  /// Ganze Zahl mit deutschem Tausenderpunkt: „1.234“.
  static func grouped(_ value: Int) -> String {
    let digits = String(value.magnitude)
    var result = ""
    for (index, digit) in digits.enumerated() {
      if index > 0, (digits.count - index) % 3 == 0 { result.append(".") }
      result.append(digit)
    }
    return value < 0 ? "-" + result : result
  }

  private static func date(_ milliseconds: Int64) -> Date {
    Date(timeIntervalSince1970: TimeInterval(milliseconds) / 1000)
  }
}
