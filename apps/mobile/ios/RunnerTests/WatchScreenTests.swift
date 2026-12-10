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
}
