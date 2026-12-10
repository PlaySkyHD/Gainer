import XCTest
@testable import Runner

/// Anzeige der Uhr je Zustand (#821): Hauptinfo, Aktionen, Steuerseite, Fußzeile und
/// VoiceOver-Texte aus `GainerWatchScreen`, dazu die neuen Vertragsfelder.
final class WatchScreenTests: XCTestCase {
  private static let now = Date(timeIntervalSince1970: 1_800_000_000)
  private static let startedAt = now.addingTimeInterval(-1_500)

  private static func ms(_ date: Date) -> Int64 {
    Int64(date.timeIntervalSince1970 * 1000)
  }

  private static let endTraining = GainerWatchScreen.Control(
    action: .end, title: "Training beenden", systemImage: "xmark", isDestructive: true)

  private static let zones = [
    GainerWatchZone(number: 1, lowerBpm: 95, upperBpm: 114),
    GainerWatchZone(number: 2, lowerBpm: 114, upperBpm: 133),
    GainerWatchZone(number: 3, lowerBpm: 133, upperBpm: 152),
    GainerWatchZone(number: 4, lowerBpm: 152, upperBpm: 171),
    GainerWatchZone(number: 5, lowerBpm: 171, upperBpm: 190),
  ]

  /// Bankdrücken, Satz 3 von 4 mit Vorwert, zwei Sätze erledigt, 164 kcal der Uhr.
  private static func readySet() -> GainerWatchState {
    var state = GainerWatchState(
      kind: .strength, sessionId: "w1", title: "Push", startedAtMs: ms(startedAt),
      exerciseName: "Bankdrücken", setLabel: "Satz 3 von 4", targetText: "80 kg × 8", setId: "s3",
      canCompleteSet: true)
    state.setPosition = 3
    state.setCount = 4
    state.setsDone = [true, true, false, false]
    state.isWarmup = false
    state.nextIsNewExercise = false
    state.allSetsDone = false
    state.hasSets = true
    state.activeEnergyKcal = 164.4
    return state
  }

  private static func cardio() -> GainerWatchState {
    var state = GainerWatchState(
      kind: .cardio, sessionId: "c1", title: "Laufen", startedAtMs: ms(startedAt), zones: zones)
    state.activeEnergyKcal = 211.6
    state.distanceMeters = 3_420.4
    return state
  }

  private static func make(
    _ state: GainerWatchState, reachable: Bool = true, running: Bool = true, bpm: Int? = 128
  ) throws -> GainerWatchScreen {
    try XCTUnwrap(
      GainerWatchScreen.make(
        state: state, phoneReachable: reachable, workoutRunning: running, heartRate: bpm, now: now))
  }

  func testIdleKeepsTheOldView() {
    XCTAssertNil(
      GainerWatchScreen.make(
        state: .idle, phoneReachable: true, workoutRunning: false, heartRate: nil, now: Self.now))
  }

  // MARK: - Krafttraining

  func testReadySetShowsDotsTargetAndCompleteSet() throws {
    let screen = try Self.make(Self.readySet())
    XCTAssertEqual(screen.id, "strength:w1")
    XCTAssertEqual(screen.title, "Bankdrücken")
    XCTAssertFalse(screen.isStatus)
    XCTAssertEqual(
      screen.main,
      .set(
        dots: GainerWatchScreen.SetDots(
          done: [true, true, false, false], current: 2,
          accessibilityLabel: "Satz 3 von 4, 2 erledigt"),
        position: "Satz 3/4", caption: "Ziel", value: "80 kg × 8", hint: nil))
    XCTAssertEqual(
      screen.primary,
      GainerWatchScreen.Control(
        action: .completeSet(setId: "s3"), title: "Satz erledigt", systemImage: "checkmark"))
    XCTAssertEqual(screen.adjustments, [])
    // „Beenden“ steht nur auf der Steuerseite.
    XCTAssertEqual(screen.controls, [Self.endTraining])
    XCTAssertEqual(
      screen.footer?.items,
      [
        GainerWatchScreen.FooterItem(systemImage: "heart.fill", text: "128"),
        GainerWatchScreen.FooterItem(text: "164 kcal"),
      ])
    XCTAssertEqual(screen.footer?.accessibilityLabel, "Puls 128, 164 Kilokalorien")
    XCTAssertNil(screen.refreshAt)
  }

  func testSetWithoutPreviousValueAsksForThePhone() throws {
    var state = Self.readySet()
    state.targetText = nil
    state.canCompleteSet = false
    state.setPosition = 1
    state.setsDone = [false, false, false, false]
    let screen = try Self.make(state)
    XCTAssertEqual(
      screen.main,
      .set(
        dots: GainerWatchScreen.SetDots(
          done: [false, false, false, false], current: 0,
          accessibilityLabel: "Satz 1 von 4, 0 erledigt"),
        position: "Satz 1/4", caption: nil, value: "Satz 1", hint: "Werte am iPhone eintragen"))
    XCTAssertNil(screen.primary)
  }

  func testWarmupSetShowsWarmupInsteadOfThePosition() throws {
    var state = Self.readySet()
    state.isWarmup = true
    state.setPosition = 1
    state.setCount = 5
    state.setsDone = [false, false, false, false, false]
    let screen = try Self.make(state)
    guard case .set(let dots, let position, _, _, _) = screen.main else {
      return XCTFail("Satz erwartet: \(screen.main)")
    }
    XCTAssertEqual(position, "Aufwärmen")
    XCTAssertEqual(dots?.accessibilityLabel, "Aufwärmen, Satz 1 von 5, 0 erledigt")
  }

  func testInconsistentSetPositionShowsNoDots() throws {
    var state = Self.readySet()
    state.setsDone = [true]
    let screen = try Self.make(state)
    guard case .set(let dots, let position, _, _, _) = screen.main else {
      return XCTFail("Satz erwartet: \(screen.main)")
    }
    XCTAssertNil(dots)
    XCTAssertEqual(position, "Satz 3/4")
  }

  func testRunningRestShowsCountdownNextSetAndAdjustments() throws {
    var state = Self.readySet()
    let end = Self.now.addingTimeInterval(75)
    state.restEndsAtMs = Self.ms(end)
    let screen = try Self.make(state)
    XCTAssertEqual(screen.title, "Pause")
    XCTAssertEqual(
      screen.main,
      .rest(endsAt: end, remainingSeconds: nil, nextLabel: "Nächster Satz", nextDetail: "80 kg × 8"))
    // „Satz erledigt“ erst nach der Pause.
    XCTAssertNil(screen.primary)
    XCTAssertEqual(
      screen.adjustments.map(\.action), [.adjustRest(deltaSeconds: -15), .adjustRest(deltaSeconds: 15)])
    XCTAssertEqual(screen.adjustments.map(\.title), ["−15 s", "+15 s"])
    XCTAssertEqual(
      screen.adjustments.map(\.accessibilityLabel), ["15 Sekunden weniger", "15 Sekunden mehr"])
    XCTAssertTrue(screen.adjustments.allSatisfy(\.isEnabled))
    XCTAssertEqual(screen.controls.map(\.action), [.endRest, .end])
    XCTAssertEqual(screen.controls.map(\.title), ["Pause beenden", "Training beenden"])
    XCTAssertEqual(screen.refreshAt, end)
  }

  func testRestWithoutTargetNamesTheNextPosition() throws {
    var state = Self.readySet()
    state.targetText = nil
    state.restEndsAtMs = Self.ms(Self.now.addingTimeInterval(30))
    let screen = try Self.make(state)
    guard case .rest(_, _, let label, let detail) = screen.main else {
      return XCTFail("Pause erwartet: \(screen.main)")
    }
    XCTAssertEqual(label, "Nächster Satz")
    XCTAssertEqual(detail, "Satz 3/4")
  }

  func testRestThatHasEndedOffersTheSetAgain() throws {
    var state = Self.readySet()
    state.restEndsAtMs = Self.ms(Self.now.addingTimeInterval(-1))
    let screen = try Self.make(state)
    XCTAssertEqual(screen.primary?.action, .completeSet(setId: "s3"))
    XCTAssertEqual(screen.adjustments, [])
    XCTAssertNil(screen.refreshAt)
  }

  func testStoppedRestShowsTheRemainingTime() throws {
    var state = Self.readySet()
    state.restRemainingSeconds = 45
    let screen = try Self.make(state)
    XCTAssertEqual(
      screen.main,
      .rest(endsAt: nil, remainingSeconds: 45, nextLabel: "Nächster Satz", nextDetail: "80 kg × 8"))
    XCTAssertEqual(screen.adjustments.count, 2)
    XCTAssertEqual(screen.controls.map(\.action), [.endRest, .end])
    XCTAssertNil(screen.refreshAt)
  }

  func testNextExerciseDuringRest() throws {
    var state = Self.readySet()
    state.exerciseName = "Kniebeuge"
    state.targetText = "100 kg × 5"
    state.setPosition = 1
    state.setsDone = [false, false, false, false]
    state.nextIsNewExercise = true
    state.restEndsAtMs = Self.ms(Self.now.addingTimeInterval(60))
    let screen = try Self.make(state)
    guard case .rest(_, _, let label, let detail) = screen.main else {
      return XCTFail("Pause erwartet: \(screen.main)")
    }
    XCTAssertEqual(label, "Nächste Übung")
    XCTAssertEqual(detail, "Kniebeuge · 100 kg × 5")

    // Ohne Pause folgt direkt „Satz bereit“ der neuen Übung.
    state.restEndsAtMs = nil
    let ready = try Self.make(state)
    XCTAssertEqual(ready.title, "Kniebeuge")
    XCTAssertEqual(ready.primary?.title, "Satz erledigt")
  }

  func testAllSetsDoneOffersTrainingBeendenAlsoDuringARest() throws {
    var state = GainerWatchState(
      kind: .strength, sessionId: "w1", title: "Push", startedAtMs: Self.ms(Self.startedAt))
    state.allSetsDone = true
    state.hasSets = true
    state.restEndsAtMs = Self.ms(Self.now.addingTimeInterval(60))
    let screen = try Self.make(state)
    XCTAssertEqual(screen.title, "Push")
    XCTAssertEqual(screen.main, .allSetsDone(since: Self.startedAt))
    XCTAssertEqual(
      screen.primary,
      GainerWatchScreen.Control(
        action: .end, title: "Training beenden", systemImage: "flag.checkered"))
    XCTAssertEqual(screen.adjustments, [])
    XCTAssertEqual(screen.controls, [Self.endTraining])
    XCTAssertNil(screen.refreshAt)
  }

  func testTrainingWithoutSets() throws {
    var state = GainerWatchState(kind: .strength, sessionId: "w1", title: "Push")
    state.allSetsDone = false
    state.hasSets = false
    let screen = try Self.make(state)
    XCTAssertEqual(screen.main, .noExercise)
    XCTAssertNil(screen.primary)
    XCTAssertEqual(screen.controls, [Self.endTraining])
    XCTAssertEqual(screen.footer?.accessibilityLabel, "Puls 128")
  }

  func testPhoneBeforeTheNewFieldsStillShowsTodaysContent() throws {
    var state = GainerWatchState(
      kind: .strength, sessionId: "w1", exerciseName: "Bankdrücken", setLabel: "Satz 2 von 4",
      targetText: "80 kg × 8", setId: "s2", canCompleteSet: true)
    let ready = try Self.make(state)
    XCTAssertEqual(
      ready.main,
      .set(dots: nil, position: "Satz 2 von 4", caption: "Ziel", value: "80 kg × 8", hint: nil))
    XCTAssertEqual(ready.primary?.action, .completeSet(setId: "s2"))

    // Ein altes iPhone versteht die Pausenbefehle nicht: keine Tasten dafür.
    state.restEndsAtMs = Self.ms(Self.now.addingTimeInterval(60))
    let rest = try Self.make(state)
    XCTAssertEqual(rest.adjustments, [])
    XCTAssertEqual(rest.controls, [Self.endTraining])

    let noSet = try Self.make(GainerWatchState(kind: .strength, sessionId: "w1"))
    XCTAssertEqual(noSet.main, .heartRate(bpm: 128, detail: nil, countdownTo: nil))
    XCTAssertEqual(noSet.footer?.accessibilityLabel, "Puls 128")
  }

  // MARK: - Erreichbarkeit

  func testUnreachablePhoneShowsTheStatusAndDisablesPhoneActions() throws {
    var state = Self.readySet()
    let screen = try Self.make(state, reachable: false, running: true)
    XCTAssertEqual(screen.title, "iPhone nicht erreichbar")
    XCTAssertTrue(screen.isStatus)
    // Die Übung aus der ersetzten Kopfzeile bleibt sichtbar.
    XCTAssertEqual(screen.subtitle, "Bankdrücken")
    XCTAssertNil(try Self.make(state).subtitle)
    // Der letzte Stand bleibt sichtbar, die Aktion ist deaktiviert.
    XCTAssertEqual(screen.main, try Self.make(state).main)
    XCTAssertEqual(screen.primary?.isEnabled, false)
    // „Training beenden“ bleibt deaktiviert stehen, darunter der lokale Ausweg.
    var disabledEnd = Self.endTraining
    disabledEnd.isEnabled = false
    XCTAssertEqual(
      screen.controls,
      [
        disabledEnd,
        GainerWatchScreen.Control(
          action: .closeOnWatch, title: "Auf der Uhr beenden", systemImage: "applewatch.slash",
          isDestructive: true),
      ])
    XCTAssertEqual(
      screen.controlsNote,
      "Beendet nur die Pulsmessung der Uhr. Die Einheit auf dem iPhone läuft weiter.")

    state.restEndsAtMs = Self.ms(Self.now.addingTimeInterval(60))
    let rest = try Self.make(state, reachable: false, running: false)
    XCTAssertTrue(rest.adjustments.allSatisfy { !$0.isEnabled })
    // Ohne laufende Sitzung der Uhr gibt es nichts lokal zu beenden.
    XCTAssertEqual(rest.controls.map(\.action), [.endRest, .end])
    XCTAssertTrue(rest.controls.allSatisfy { !$0.isEnabled })
    // Mit laufender Sitzung bleiben alle drei Pausenaktionen deaktiviert sichtbar.
    let restRunning = try Self.make(state, reachable: false, running: true)
    XCTAssertEqual(restRunning.controls.map(\.action), [.endRest, .end, .closeOnWatch])
    XCTAssertEqual(restRunning.controls.map(\.isEnabled), [false, false, true])
    XCTAssertTrue(restRunning.adjustments.allSatisfy { !$0.isEnabled })
  }

  func testUnreachableCardioKeepsPauseDisabledBesideTheLocalClose() throws {
    let screen = try Self.make(Self.cardio(), reachable: false, running: true)
    XCTAssertEqual(screen.title, "iPhone nicht erreichbar")
    XCTAssertEqual(screen.subtitle, "Laufen")
    XCTAssertEqual(screen.controls.map(\.action), [.pause, .end, .closeOnWatch])
    XCTAssertEqual(screen.controls.map(\.isEnabled), [false, false, true])
    XCTAssertEqual(screen.controlsNote, GainerWatchScreen.localCloseNote)
  }

  func testReachablePhoneNeverOffersTheLocalClose() throws {
    for state in [Self.readySet(), Self.cardio()] {
      let screen = try Self.make(state, reachable: true, running: true)
      XCTAssertFalse(screen.controls.contains { $0.action == .closeOnWatch })
    }
  }

  // MARK: - Cardio

  func testRunningCardioShowsDurationZoneBandAndValues() throws {
    let state = Self.cardio()
    let screen = try Self.make(state, bpm: 142)
    XCTAssertEqual(screen.title, "Laufen")
    XCTAssertEqual(
      screen.main,
      .cardio(
        since: Self.startedAt, pausedSeconds: nil,
        band: GainerWatchScreen.ZoneBand(
          zones: [1, 2, 3, 4, 5], current: 3, label: "Zone 3", heartRate: 142,
          accessibilityLabel: "Zone 3, Puls 142")))
    XCTAssertNil(screen.primary)
    XCTAssertEqual(screen.controls.map(\.action), [.pause, .end])
    XCTAssertEqual(screen.controls.map(\.title), ["Pause", "Beenden"])
    XCTAssertEqual(screen.controlsNote, "Ab 1 Minute wird gespeichert.")
    XCTAssertEqual(
      screen.footer?.items,
      [
        GainerWatchScreen.FooterItem(systemImage: "location.fill", text: "3,42 km"),
        GainerWatchScreen.FooterItem(text: "212 kcal"),
      ])
    XCTAssertEqual(screen.footer?.accessibilityLabel, "3,42 Kilometer, 212 Kilokalorien")
  }

  func testCardioWithoutHeartRateOrWatchValues() throws {
    var state = Self.cardio()
    state.activeEnergyKcal = nil
    state.distanceMeters = nil
    let screen = try Self.make(state, bpm: nil)
    guard case .cardio(_, _, let band) = screen.main else {
      return XCTFail("Cardio erwartet: \(screen.main)")
    }
    XCTAssertNil(band.current)
    XCTAssertEqual(band.label, "Kein Signal")
    XCTAssertEqual(band.accessibilityLabel, "Kein Signal")
    // Ohne Uhrwerte nur der Puls, nie eine Schätzung.
    XCTAssertEqual(
      screen.footer?.items, [GainerWatchScreen.FooterItem(systemImage: "heart.fill", text: "–")])
    XCTAssertEqual(screen.footer?.accessibilityLabel, "Kein Puls")
  }

  func testCardioBelowTheFirstZoneMarksNothing() throws {
    let screen = try Self.make(Self.cardio(), bpm: 80)
    guard case .cardio(_, _, let band) = screen.main else {
      return XCTFail("Cardio erwartet: \(screen.main)")
    }
    XCTAssertNil(band.current)
    XCTAssertNil(band.label)
    XCTAssertEqual(band.accessibilityLabel, "Puls 80")
  }

  func testCardioWithEnergyButWithoutDistanceShowsThePulse() throws {
    var state = Self.cardio()
    state.distanceMeters = nil
    let screen = try Self.make(state, bpm: 120)
    XCTAssertEqual(screen.footer?.accessibilityLabel, "Puls 120, 212 Kilokalorien")
  }

  func testPausedCardioOffersResumeOnTheMainPage() throws {
    var state = Self.cardio()
    state.pausedAtMs = Self.ms(Self.now.addingTimeInterval(-100))
    state.pausedSeconds = 20
    let screen = try Self.make(state, bpm: 110)
    guard case .cardio(let since, let paused, _) = screen.main else {
      return XCTFail("Cardio erwartet: \(screen.main)")
    }
    XCTAssertNil(since)
    // 1 400 s bis zur offenen Pause, davon 20 s frühere Pausen.
    XCTAssertEqual(paused, 1_380)
    XCTAssertEqual(
      screen.primary,
      GainerWatchScreen.Control(action: .resume, title: "Fortsetzen", systemImage: "play.fill"))
    XCTAssertEqual(screen.controls.map(\.action), [.resume, .end])
  }

  // MARK: - Erholung und Ruhemessung

  func testRecoveryCountsDownSixtySecondsAfterTheEnd() throws {
    let ended = Self.now.addingTimeInterval(-22)
    let state = GainerWatchState(
      kind: .recovery, sessionId: "c1", title: "Erholung", startedAtMs: Self.ms(ended))
    let screen = try Self.make(state, bpm: 131)
    XCTAssertEqual(screen.title, "Erholung")
    XCTAssertEqual(
      screen.main,
      .heartRate(bpm: 131, detail: "Ruhig bleiben", countdownTo: ended.addingTimeInterval(60)))
    XCTAssertNil(screen.primary)
    XCTAssertNil(screen.footer)
    XCTAssertEqual(screen.controls, [])
    XCTAssertNil(screen.controlsNote)

    let late = try XCTUnwrap(
      GainerWatchScreen.make(
        state: state, phoneReachable: true, workoutRunning: true, heartRate: 120,
        now: Self.now.addingTimeInterval(60)))
    XCTAssertEqual(late.main, .heartRate(bpm: 120, detail: "Ruhig bleiben", countdownTo: nil))

    // Auch in der Erholung bietet die Uhr ohne iPhone den lokalen Ausweg.
    let offline = try Self.make(state, reachable: false, running: true, bpm: 131)
    XCTAssertEqual(offline.controls.map(\.action), [.closeOnWatch])
  }

  func testMeasurementShowsThePulse() throws {
    let state = GainerWatchState(kind: .measurement, sessionId: "m1", title: "Ruhemessung")
    let screen = try Self.make(state, bpm: 58)
    XCTAssertEqual(screen.title, "Ruhemessung")
    XCTAssertEqual(
      screen.main, .heartRate(bpm: 58, detail: "Ruhig sitzen bleiben.", countdownTo: nil))
    XCTAssertNil(screen.footer)
    XCTAssertEqual(screen.controls, [])
  }

  func testScreenIdFollowsKindAndSession() throws {
    XCTAssertEqual(try Self.make(Self.cardio()).id, "cardio:c1")
    var recovery = Self.cardio()
    recovery.kind = .recovery
    XCTAssertEqual(try Self.make(recovery).id, "recovery:c1")
  }

  // MARK: - Zahlen

  func testNumbersAreFormattedInGerman() {
    XCTAssertEqual(GainerWatchScreen.kilometers(3_420), "3,42")
    XCTAssertEqual(GainerWatchScreen.kilometers(3_400), "3,4")
    XCTAssertEqual(GainerWatchScreen.kilometers(5_000), "5")
    XCTAssertEqual(GainerWatchScreen.kilometers(950), "0,95")
    XCTAssertEqual(GainerWatchScreen.kilometers(1_050), "1,05")
    XCTAssertEqual(GainerWatchScreen.kilometers(12_345_000), "12.345")
    XCTAssertNil(GainerWatchScreen.kilometers(3))
    XCTAssertNil(GainerWatchScreen.kilometers(.nan))
    XCTAssertEqual(GainerWatchScreen.grouped(999), "999")
    XCTAssertEqual(GainerWatchScreen.grouped(1_234), "1.234")
    XCTAssertEqual(GainerWatchScreen.grouped(1_234_567), "1.234.567")
    XCTAssertEqual(
      GainerWatchScreen.footer(heartRate: 90, energyKcal: 1_234.4, distanceMeters: nil).items.last,
      GainerWatchScreen.FooterItem(text: "1.234 kcal"))
  }

  // MARK: - Kronen-Eingabe (#832)

  private static func setInput(
    kind: String = "strength", unit: String = "kg", weightKg: Double? = 80,
    repetitions: Int? = 8, previousText: String? = "80 × 8"
  ) -> GainerWatchSetInput {
    GainerWatchSetInput(
      exerciseKind: kind, weightUnit: unit, weightKg: weightKg, repetitions: repetitions,
      previousText: previousText, valuesChangedAtMs: nil)
  }

  /// `readySet()` mit Werte-Eingabe und dem Entwurf, den die Uhr daraus übernimmt.
  private static func entryState(_ input: GainerWatchSetInput = setInput())
    -> (GainerWatchState, GainerWatchSetDraft?)
  {
    var state = readySet()
    state.setInput = input
    return (state, GainerWatchSetDraft.adopting(nil, state: state))
  }

  private static func makeEntry(
    _ state: GainerWatchState, draft: GainerWatchSetDraft?, reachable: Bool = true,
    at time: Date = now
  ) throws -> GainerWatchScreen {
    try XCTUnwrap(
      GainerWatchScreen.make(
        state: state, phoneReachable: reachable, workoutRunning: true, heartRate: 128, now: time,
        setDraft: draft))
  }

  private struct NoValueFields: Error {}

  private static func entry(_ screen: GainerWatchScreen) throws -> GainerWatchScreen.SetEntry {
    guard case .setEntry(_, _, let entry) = screen.main else { throw NoValueFields() }
    return entry
  }

  func testReadySetWithInputShowsTheLastValuesInTheFields() throws {
    let (state, draft) = Self.entryState()
    let screen = try Self.makeEntry(state, draft: draft)
    XCTAssertEqual(screen.title, "Bankdrücken")
    guard case .setEntry(let dots, let position, let entry) = screen.main else {
      return XCTFail("keine Wertfelder")
    }
    XCTAssertEqual(dots?.current, 2)
    XCTAssertEqual(position, "Satz 3/4")
    XCTAssertEqual(entry.setId, "s3")
    XCTAssertEqual(entry.inputId, "s3:strength:kg:0")
    XCTAssertEqual(entry.line, "zuletzt 80 × 8")
    XCTAssertFalse(entry.lineIsHint)
    XCTAssertEqual(entry.initialFocus, .repetitions)
    XCTAssertEqual(
      entry.fields,
      [
        .init(
          field: .weight, label: "Kg", value: "80", accessibilityLabel: "Gewicht",
          accessibilityValue: "80 Kilogramm", scale: .init(step: 0.5, minimum: 0, maximum: 10_000),
          crownStart: 80),
        .init(
          field: .repetitions, label: "Wdh.", value: "8", accessibilityLabel: "Wiederholungen",
          accessibilityValue: "8", scale: .init(step: 1, minimum: 1, maximum: 10_000),
          crownStart: 8),
      ])
    XCTAssertEqual(
      screen.primary,
      GainerWatchScreen.Control(
        action: .completeSet(setId: "s3"), title: "Satz erledigt", systemImage: "checkmark"))
    XCTAssertNil(screen.refreshAt)
  }

  func testTurnedValuesAppearInTheFields() throws {
    var (state, draft) = Self.entryState()
    _ = draft?.turn(.repetitions, crown: 7, at: Self.now)
    _ = draft?.turn(.weight, crown: 82.5, at: Self.now)
    state.canCompleteSet = false
    let entry = try Self.entry(try Self.makeEntry(state, draft: draft))
    XCTAssertEqual(entry.fields.map(\.value), ["82,5", "7"])
    XCTAssertEqual(entry.fields.map(\.accessibilityValue), ["82,5 Kilogramm", "7"])
    XCTAssertEqual(entry.inputId, "s3:strength:kg:0", "eigene Drehungen setzen die Krone nicht neu")
    XCTAssertEqual(entry.line, "zuletzt 80 × 8")
  }

  func testSetEntryWithoutValuesWaitsForTheCrown() throws {
    var (state, draft) = Self.entryState(
      Self.setInput(weightKg: nil, repetitions: nil, previousText: nil))
    state.targetText = nil
    state.canCompleteSet = false
    let screen = try Self.makeEntry(state, draft: draft)
    let entry = try Self.entry(screen)
    XCTAssertEqual(entry.line, "Mit Krone einstellen")
    XCTAssertEqual(entry.fields.map(\.value), ["–", "–"])
    XCTAssertEqual(entry.fields.map(\.accessibilityValue), ["kein Wert", "kein Wert"])
    XCTAssertEqual(entry.fields.map(\.crownStart), [0, 1])
    XCTAssertEqual(entry.initialFocus, .weight)
    XCTAssertEqual(screen.primary?.isEnabled, false, "ohne Pflichtwerte kein „Satz erledigt“")

    _ = draft?.turn(.weight, crown: 0.5, at: Self.now)
    _ = draft?.turn(.weight, crown: 40, at: Self.now)
    _ = draft?.turn(.repetitions, crown: 0, at: Self.now)
    _ = draft?.turn(.repetitions, crown: 10, at: Self.now)
    let filled = try Self.makeEntry(state, draft: draft)
    XCTAssertEqual(try Self.entry(filled).fields.map(\.value), ["40", "10"])
    XCTAssertEqual(filled.primary?.isEnabled, true)
  }

  func testLimitHintReplacesTheLineForTwoSeconds() throws {
    let (state, start) = Self.entryState(Self.setInput(repetitions: 1))
    var draft = start
    _ = draft?.turn(.repetitions, crown: 0, at: Self.now)
    let screen = try Self.makeEntry(state, draft: draft)
    let entry = try Self.entry(screen)
    XCTAssertEqual(entry.line, "Mindestens 1 Wdh.")
    XCTAssertTrue(entry.lineIsHint)
    XCTAssertEqual(screen.refreshAt, Self.now.addingTimeInterval(2))

    let later = try Self.makeEntry(state, draft: draft, at: Self.now.addingTimeInterval(2))
    XCTAssertEqual(try Self.entry(later).line, "zuletzt 80 × 8")
    XCTAssertFalse(try Self.entry(later).lineIsHint)
    XCTAssertNil(later.refreshAt)
  }

  func testBodyweightOnlyShowsOnlyRepetitions() throws {
    let (state, draft) = Self.entryState(
      Self.setInput(kind: "bodyweightOnly", weightKg: nil, repetitions: 12, previousText: "12 Wdh."))
    let entry = try Self.entry(try Self.makeEntry(state, draft: draft))
    XCTAssertEqual(entry.fields.map(\.field), [.repetitions])
    XCTAssertEqual(entry.line, "zuletzt 12 Wdh.")
  }

  func testLoadedAssistedAndPoundsUseTheIPhoneLabels() throws {
    let (loadedState, loaded) = Self.entryState(Self.setInput(kind: "bodyweightLoaded", weightKg: nil))
    let loadedField = try XCTUnwrap(try Self.entry(try Self.makeEntry(loadedState, draft: loaded)).fields.first)
    XCTAssertEqual(loadedField.label, "+Kg")
    XCTAssertEqual(loadedField.value, "–")
    XCTAssertEqual(loadedField.accessibilityLabel, "Zusatzgewicht")

    let (assistedState, assisted) = Self.entryState(
      Self.setInput(kind: "assisted", unit: "lbs", weightKg: 20))
    let assistedEntry = try Self.entry(try Self.makeEntry(assistedState, draft: assisted))
    let assistedField = try XCTUnwrap(assistedEntry.fields.first)
    XCTAssertEqual(assistedField.label, "Unterst. Lbs")
    XCTAssertEqual(assistedField.value, "44,09")
    XCTAssertEqual(assistedField.accessibilityLabel, "Unterstützung")
    XCTAssertEqual(assistedField.accessibilityValue, "44,09 Pfund")
    XCTAssertEqual(assistedField.scale, .init(step: 1, minimum: 0, maximum: 22_046))
    XCTAssertEqual(assistedEntry.inputId, "s3:assisted:lbs:0")
  }

  func testUnreachablePhoneKeepsTheFieldsButNotCompleteSet() throws {
    let (state, draft) = Self.entryState()
    let screen = try Self.makeEntry(state, draft: draft, reachable: false)
    XCTAssertEqual(screen.title, "iPhone nicht erreichbar")
    XCTAssertTrue(screen.isStatus)
    XCTAssertEqual(try Self.entry(screen).fields.map(\.value), ["80", "8"])
    XCTAssertEqual(screen.primary?.title, "Satz erledigt")
    XCTAssertEqual(screen.primary?.isEnabled, false)
  }

  func testWarmupSetEntryShowsWarmup() throws {
    var (state, draft) = Self.entryState()
    state.isWarmup = true
    draft = GainerWatchSetDraft.adopting(draft, state: state)
    guard case .setEntry(_, let position, _) = try Self.makeEntry(state, draft: draft).main else {
      return XCTFail("keine Wertfelder")
    }
    XCTAssertEqual(position, "Aufwärmen")
  }

  func testRestAndNextExerciseShowNoValueFields() throws {
    let (base, draft) = Self.entryState()
    var state = base
    state.restEndsAtMs = Self.ms(Self.now.addingTimeInterval(75))
    state.nextIsNewExercise = true
    let screen = try Self.makeEntry(state, draft: draft)
    XCTAssertEqual(screen.title, "Pause")
    guard case .rest = screen.main else { return XCTFail("keine Pause") }
  }

  func testWithoutSetInputOrMatchingDraftTheTargetStays() throws {
    // Älteres iPhone ohne Werte-Eingabe: „Ziel …“ wie bisher, auch mit altem Entwurf der Uhr.
    let (withInput, draft) = Self.entryState()
    var old = withInput
    old.setInput = nil
    let screen = try Self.makeEntry(old, draft: draft)
    guard case .set(_, _, let caption, let value, _) = screen.main else {
      return XCTFail("kein Ziel")
    }
    XCTAssertEqual(caption, "Ziel")
    XCTAssertEqual(value, "80 kg × 8")
    XCTAssertEqual(screen.primary?.isEnabled, true)

    // Ein Entwurf eines anderen Satzes zeigt keine fremden Werte.
    var next = withInput
    next.setId = "s4"
    guard case .set = try Self.makeEntry(next, draft: draft).main else {
      return XCTFail("fremder Entwurf gezeigt")
    }
    // Unbekannte Übungsart: kein Entwurf, „Satz bereit“ ohne Krone.
    let (unknown, none) = Self.entryState(Self.setInput(kind: "timed"))
    XCTAssertNil(none)
    guard case .set = try Self.makeEntry(unknown, draft: none).main else {
      return XCTFail("Krone ohne bekannte Übungsart")
    }
  }

  // MARK: - Vertrag

  func testNewStateFieldsRoundTrip() throws {
    var state = Self.readySet()
    state.distanceMeters = 12.5
    let data = try XCTUnwrap(GainerWatchWire.encodeData(state))
    XCTAssertEqual(GainerWatchWire.decodeData(GainerWatchState.self, from: data), state)
  }

  func testStateWithoutTheNewFieldsStaysReadable() throws {
    // Zustand eines iPhones vor #821.
    let legacy = try XCTUnwrap(
      GainerWatchWire.decodeData(
        GainerWatchState.self,
        from: Data(
          #"{"schemaVersion":1,"kind":"strength","sessionId":"w1","zones":[],"setLabel":"Satz 2 von 4","setId":"s2","canCompleteSet":true}"#
            .utf8)))
    XCTAssertEqual(legacy.setLabel, "Satz 2 von 4")
    XCTAssertNil(legacy.setPosition)
    XCTAssertNil(legacy.setsDone)
    XCTAssertNil(legacy.hasSets)
    XCTAssertFalse(legacy.acceptsRestCommands)
  }

  func testOldWatchIgnoresTheNewFields() throws {
    /// Felder, die eine Uhr vor #821 kennt.
    struct OldState: Decodable {
      let schemaVersion: Int
      let kind: GainerWatchKind
      let sessionId: String?
      let setLabel: String?
      let zones: [GainerWatchZone]
      let canCompleteSet: Bool
    }
    let data = try XCTUnwrap(GainerWatchWire.encodeData(Self.readySet()))
    let old = try JSONDecoder().decode(OldState.self, from: data)
    XCTAssertEqual(old.kind, .strength)
    XCTAssertEqual(old.setLabel, "Satz 3 von 4")
    XCTAssertTrue(old.canCompleteSet)
  }

  func testRestCommandsCarryTheirDelta() throws {
    let adjust = GainerWatchMessage.command(.adjustRest, sessionId: "w1", deltaSeconds: -15)
    let payload = try XCTUnwrap(GainerWatchWire.encode(adjust))
    let decoded = try XCTUnwrap(GainerWatchWire.decode(GainerWatchMessage.self, from: payload))
    XCTAssertEqual(decoded.command, .adjustRest)
    XCTAssertEqual(decoded.deltaSeconds, -15)
    XCTAssertEqual(decoded.sessionId, "w1")

    let end = GainerWatchMessage.command(.endRest, sessionId: "w1")
    XCTAssertNil(end.deltaSeconds)
    XCTAssertTrue(Self.readySet().acceptsRestCommands)
    XCTAssertFalse(Self.cardio().acceptsRestCommands)
  }

  func testNewWatchValuesAloneDoNotAnswerACommand() {
    let state = Self.cardio()
    var values = state
    values.activeEnergyKcal = 230
    values.distanceMeters = 3_600
    XCTAssertTrue(values.matchesIgnoringWatchValues(state))

    var paused = values
    paused.pausedAtMs = Self.ms(Self.now)
    XCTAssertFalse(paused.matchesIgnoringWatchValues(state))

    var nextSet = Self.readySet()
    nextSet.setId = "s4"
    XCTAssertFalse(nextSet.matchesIgnoringWatchValues(Self.readySet()))
  }

  func testSetInputRoundTripsAndOlderPhonesSendNone() throws {
    var state = Self.readySet()
    state.setInput = GainerWatchSetInput(
      exerciseKind: "assisted", weightUnit: "lbs", weightKg: 20, repetitions: 8,
      previousText: "20 kg × 8", valuesChangedAtMs: Self.ms(Self.now))
    let data = try XCTUnwrap(GainerWatchWire.encodeData(state))
    XCTAssertEqual(GainerWatchWire.decodeData(GainerWatchState.self, from: data), state)

    let withoutInput = try XCTUnwrap(GainerWatchWire.encodeData(Self.readySet()))
    XCTAssertNil(GainerWatchWire.decodeData(GainerWatchState.self, from: withoutInput)?.setInput)
  }

  func testCompleteSetCarriesTheValuesOnlyForCompleteSet() throws {
    let values = GainerWatchSetValues(weightKg: 82.5, repetitions: 7, editedAtMs: Self.ms(Self.now))
    let complete = GainerWatchMessage.command(
      .completeSet, sessionId: "w1", setId: "s3", values: values)
    let payload = try XCTUnwrap(GainerWatchWire.encode(complete))
    let decoded = try XCTUnwrap(GainerWatchWire.decode(GainerWatchMessage.self, from: payload))
    XCTAssertEqual(decoded.command, .completeSet)
    XCTAssertEqual(decoded.setId, "s3")
    XCTAssertEqual(decoded.weightKg, 82.5)
    XCTAssertEqual(decoded.repetitions, 7)
    XCTAssertEqual(decoded.editedAtMs, Self.ms(Self.now))

    let end = GainerWatchMessage.command(.endRest, sessionId: "w1", values: values)
    XCTAssertNil(end.weightKg)
    XCTAssertNil(end.repetitions)
    XCTAssertNil(end.editedAtMs)

    let withoutValues = GainerWatchMessage.command(.completeSet, sessionId: "w1", setId: "s3")
    XCTAssertNil(withoutValues.repetitions)
  }

  func testOldPhoneIgnoresTheValuesOfCompleteSet() throws {
    /// Felder eines Befehls, die ein iPhone vor #832 kennt.
    struct OldMessage: Decodable {
      let schemaVersion: Int
      let command: GainerWatchCommandType?
      let sessionId: String?
      let setId: String?
    }
    let message = GainerWatchMessage.command(
      .completeSet, sessionId: "w1", setId: "s3",
      values: GainerWatchSetValues(weightKg: 80, repetitions: 7, editedAtMs: nil))
    let data = try JSONEncoder().encode(message)
    let old = try JSONDecoder().decode(OldMessage.self, from: data)
    XCTAssertEqual(old.command, .completeSet)
    XCTAssertEqual(old.setId, "s3")
  }
}
