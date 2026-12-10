import XCTest
@testable import Runner

/// Werte-Eingabe mit der Krone (#832): Startwerte, Fokus, Schritte, Einrasten, Grenzen,
/// Hinweise, Formatierung und die Übernahmeregel aus `GainerWatchSetDraft`.
final class WatchSetDraftTests: XCTestCase {
  private static let now = Date(timeIntervalSince1970: 1_800_000_000)

  private static func ms(_ date: Date) -> Int64 {
    Int64(date.timeIntervalSince1970 * 1000)
  }

  private static func input(
    kind: String = "strength", unit: String = "kg", weightKg: Double? = 80,
    repetitions: Int? = 8, previousText: String? = "80 × 8", changedAt: Date? = nil
  ) -> GainerWatchSetInput {
    GainerWatchSetInput(
      exerciseKind: kind, weightUnit: unit, weightKg: weightKg, repetitions: repetitions,
      previousText: previousText, valuesChangedAtMs: changedAt.map(ms))
  }

  private static func draft(_ input: GainerWatchSetInput = input(), setId: String = "s3") throws
    -> GainerWatchSetDraft
  {
    try XCTUnwrap(GainerWatchSetDraft(setId: setId, input: input))
  }

  private static func state(setId: String = "s3", input: GainerWatchSetInput?) -> GainerWatchState {
    var state = GainerWatchState(
      kind: .strength, sessionId: "w1", exerciseName: "Bankdrücken", setId: setId,
      canCompleteSet: true)
    state.setInput = input
    return state
  }

  // MARK: - Startwerte und Felder

  func testUnknownKindOrUnitHasNoDraft() {
    XCTAssertNil(GainerWatchSetDraft(setId: "s1", input: Self.input(kind: "timed")))
    XCTAssertNil(GainerWatchSetDraft(setId: "s1", input: Self.input(unit: "stone")))
  }

  func testFieldsAndRequiredValuesFollowTheExerciseKind() throws {
    let strength = try Self.draft()
    XCTAssertEqual(strength.fields, [.weight, .repetitions])
    XCTAssertTrue(strength.isComplete)
    XCTAssertEqual(strength.initialFocus, .repetitions)

    let bodyweight = try Self.draft(Self.input(kind: "bodyweightOnly", weightKg: 20, repetitions: 10))
    XCTAssertEqual(bodyweight.fields, [.repetitions])
    XCTAssertNil(bodyweight.weightKg)
    XCTAssertEqual(bodyweight.initialFocus, .repetitions)
    XCTAssertEqual(bodyweight.values.weightKg, nil)

    let loaded = try Self.draft(Self.input(kind: "bodyweightLoaded", weightKg: nil, repetitions: 8))
    XCTAssertTrue(loaded.isComplete, "Zusatzgewicht darf leer bleiben")
    XCTAssertEqual(loaded.initialFocus, .repetitions)

    let assisted = try Self.draft(Self.input(kind: "assisted", weightKg: nil, repetitions: 8))
    XCTAssertFalse(assisted.isComplete, "Unterstützung ist Pflicht")
    XCTAssertEqual(assisted.initialFocus, .weight)
  }

  func testWithoutValuesTheFirstMissingRequiredValueGetsTheCrown() throws {
    let empty = try Self.draft(Self.input(weightKg: nil, repetitions: nil, previousText: nil))
    XCTAssertFalse(empty.isComplete)
    XCTAssertEqual(empty.initialFocus, .weight)
    XCTAssertEqual(empty.text(.weight), "–")
    XCTAssertEqual(empty.text(.repetitions), "–")
    XCTAssertEqual(empty.previousLine, "Mit Krone einstellen")

    let noReps = try Self.draft(Self.input(weightKg: 40, repetitions: nil))
    XCTAssertEqual(noReps.initialFocus, .repetitions)
    let zeroReps = try Self.draft(Self.input(repetitions: 0))
    XCTAssertFalse(zeroReps.isComplete)
  }

  func testInStandardSizeATapMovesTheCrownAndKeepsIt() {
    var focus = GainerWatchSetDraft.CrownFocus(initial: .repetitions, stacked: false)
    XCTAssertEqual(focus.field, .repetitions)
    focus.tap(.weight, current: .repetitions)
    XCTAssertEqual(focus.field, .weight)
    focus.tap(.weight, current: .weight)
    XCTAssertEqual(focus.field, .weight)
  }

  func testInLargeTextASecondTapReturnsTheCrownToScrolling() {
    var focus = GainerWatchSetDraft.CrownFocus(initial: .repetitions, stacked: true)
    XCTAssertNil(focus.field)
    // watchOS kann den Fokus beim Antippen schon vor der Geste auf das Feld setzen.
    focus.tap(.weight, current: .weight)
    XCTAssertEqual(focus.field, .weight)
    focus.tap(.weight, current: .weight)
    XCTAssertNil(focus.field)
    // Ohne vorgezogenen Fokus gilt dasselbe.
    focus.tap(.repetitions, current: nil)
    XCTAssertEqual(focus.field, .repetitions)
    focus.tap(.repetitions, current: .repetitions)
    XCTAssertNil(focus.field)
  }

  func testInLargeTextATapGetsALostCrownBack() {
    var focus = GainerWatchSetDraft.CrownFocus(initial: .repetitions, stacked: true)
    focus.tap(.repetitions, current: nil)
    // watchOS hat den Fokus genommen; das Feld zeigt keine Umrandung mehr.
    focus.tap(.repetitions, current: nil)
    XCTAssertEqual(focus.field, .repetitions)
  }

  func testImplausibleStartValuesAreEmpty() throws {
    let draft = try Self.draft(Self.input(weightKg: 10_000.5, repetitions: 10_001))
    XCTAssertNil(draft.weightKg)
    XCTAssertNil(draft.repetitions)
    XCTAssertNil(try Self.draft(Self.input(weightKg: -1)).weightKg)
    XCTAssertNil(try Self.draft(Self.input(weightKg: .infinity)).weightKg)
  }

  // MARK: - Krone

  func testOneDetentDownSetsOneRepetitionLess() throws {
    var draft = try Self.draft()
    XCTAssertEqual(draft.turn(.repetitions, crown: 7.6, at: Self.now), .init())
    XCTAssertEqual(draft.repetitions, 8, "ohne überschrittene Raste ändert sich nichts")
    XCTAssertNil(draft.editedAt)

    XCTAssertEqual(draft.turn(.repetitions, crown: 7, at: Self.now), .init())
    XCTAssertEqual(draft.repetitions, 7)
    XCTAssertEqual(draft.editedAt, Self.now)
    XCTAssertEqual(draft.values, GainerWatchSetValues(weightKg: 80, repetitions: 7, editedAtMs: Self.ms(Self.now)))
  }

  func testSmallWayBackDoesNotJumpAStep() throws {
    var draft = try Self.draft()
    _ = draft.turn(.weight, crown: 82, at: Self.now)
    XCTAssertEqual(draft.weightKg, 82)
    _ = draft.turn(.weight, crown: 81.7, at: Self.now)
    XCTAssertEqual(draft.weightKg, 82)
    _ = draft.turn(.weight, crown: 81.5, at: Self.now)
    XCTAssertEqual(draft.weightKg, 81.5)
    _ = draft.turn(.weight, crown: 83.2, at: Self.now)
    XCTAssertEqual(draft.weightKg, 83, "mehrere Rasten auf einmal")
  }

  func testStartBetweenTwoStepsSnapsInTheTurningDirection() throws {
    var up = try Self.draft(Self.input(weightKg: 81.25))
    _ = up.turn(.weight, crown: 81.4, at: Self.now)
    XCTAssertEqual(up.weightKg, 81.25)
    _ = up.turn(.weight, crown: 81.5, at: Self.now)
    XCTAssertEqual(up.weightKg, 81.5)
    XCTAssertEqual(up.text(.weight), "81,5")

    var down = try Self.draft(Self.input(weightKg: 81.25))
    _ = down.turn(.weight, crown: 81, at: Self.now)
    XCTAssertEqual(down.weightKg, 81)
    XCTAssertEqual(down.text(.weight), "81")

    // Auch eine Krone, die in Schritten ab dem Start zählt, landet auf der nächsten Stufe.
    var relative = try Self.draft(Self.input(weightKg: 81.25))
    _ = relative.turn(.weight, crown: 81.75, at: Self.now)
    XCTAssertEqual(relative.weightKg, 81.5)
  }

  func testPoundAccountsStepInWholePounds() throws {
    var draft = try Self.draft(Self.input(unit: "lbs", weightKg: 80))
    XCTAssertEqual(draft.scale(.weight), .init(step: 1, minimum: 0, maximum: 22_046))
    XCTAssertEqual(draft.text(.weight), "176,37")
    _ = draft.turn(.weight, crown: 176, at: Self.now)
    XCTAssertEqual(draft.text(.weight), "176")
    XCTAssertEqual(try XCTUnwrap(draft.values.weightKg) * 2.20462, 176, accuracy: 1e-9)
    XCTAssertEqual(draft.accessibilityValue(.weight), "176 Pfund")
    XCTAssertEqual(draft.label(.weight), "Lbs")
    // Der Rundungsrest der Umrechnung zählt nicht als Wert zwischen zwei Stufen.
    _ = draft.turn(.weight, crown: 176.6, at: Self.now)
    XCTAssertEqual(draft.text(.weight), "176")
    _ = draft.turn(.weight, crown: 177, at: Self.now)
    XCTAssertEqual(draft.text(.weight), "177")
  }

  func testLimitsHoldTheValueAndShowAHintForTwoSeconds() throws {
    var draft = try Self.draft(Self.input(repetitions: 2))
    XCTAssertEqual(draft.turn(.repetitions, crown: 1, at: Self.now), .init())
    XCTAssertEqual(draft.repetitions, 1)
    XCTAssertNil(draft.hint, "erst weiteres Drehen an der Grenze zeigt den Hinweis")

    let turn = draft.turn(.repetitions, crown: 0, at: Self.now)
    XCTAssertEqual(turn, .init(resetCrown: 1, hint: "Mindestens 1 Wdh."))
    XCTAssertEqual(draft.repetitions, 1)
    XCTAssertEqual(draft.activeHint(at: Self.now.addingTimeInterval(1.9))?.text, "Mindestens 1 Wdh.")
    XCTAssertNil(draft.activeHint(at: Self.now.addingTimeInterval(2)))

    _ = draft.turn(.repetitions, crown: 2, at: Self.now)
    XCTAssertNil(draft.hint, "eine Änderung beendet den Hinweis")
  }

  func testLimitTextsPerFieldAndUnit() throws {
    var kg = try Self.draft(Self.input(weightKg: 0))
    XCTAssertEqual(kg.turn(.weight, crown: -0.5, at: Self.now).hint, "Mindestens 0 kg")
    var maxKg = try Self.draft(Self.input(weightKg: 10_000))
    XCTAssertEqual(maxKg.turn(.weight, crown: 10_000.5, at: Self.now).hint, "Höchstens 10000 kg")
    var maxReps = try Self.draft(Self.input(repetitions: 10_000))
    XCTAssertEqual(maxReps.turn(.repetitions, crown: 10_001, at: Self.now).hint, "Höchstens 10000 Wdh.")
    var lbs = try Self.draft(Self.input(unit: "lbs", weightKg: 0))
    XCTAssertEqual(lbs.turn(.weight, crown: -1, at: Self.now).hint, "Mindestens 0 lbs")
    let maxLbs = try Self.draft(Self.input(unit: "lbs", weightKg: nil))
    XCTAssertEqual(maxLbs.limitText(.weight, atMaximum: true), "Höchstens 22046 lbs")

    // Eine Drehung über die Grenze hinaus hält den Wert an der Grenze.
    var beyond = try Self.draft(Self.input(weightKg: 9_999.5))
    XCTAssertEqual(beyond.turn(.weight, crown: 10_001, at: Self.now), .init(resetCrown: 10_000))
    XCTAssertEqual(beyond.weightKg, 10_000)
  }

  func testFirstDetentOnAnEmptyFieldSetsTheLowerBound() throws {
    var draft = try Self.draft(Self.input(weightKg: nil, repetitions: nil, previousText: nil))
    XCTAssertEqual(draft.crownStart(.weight), 0)
    XCTAssertEqual(draft.turn(.weight, crown: 0.3, at: Self.now), .init())
    XCTAssertNil(draft.weightKg)
    XCTAssertEqual(draft.turn(.weight, crown: 0.5, at: Self.now), .init(resetCrown: 0))
    XCTAssertEqual(draft.weightKg, 0)
    XCTAssertEqual(draft.turn(.repetitions, crown: 0, at: Self.now), .init(resetCrown: 1))
    XCTAssertEqual(draft.repetitions, 1)
    XCTAssertTrue(draft.isComplete, "0 kg × 1 ist vollständig")
  }

  func testFortyKilogramsTimesTen() throws {
    var draft = try Self.draft(Self.input(weightKg: nil, repetitions: nil, previousText: nil))
    _ = draft.turn(.weight, crown: 0.5, at: Self.now)
    _ = draft.turn(.weight, crown: 40, at: Self.now)
    _ = draft.turn(.repetitions, crown: 2, at: Self.now)
    _ = draft.turn(.repetitions, crown: 10, at: Self.now)
    XCTAssertEqual(draft.values.weightKg, 40)
    XCTAssertEqual(draft.values.repetitions, 10)
    XCTAssertTrue(draft.isComplete)
  }

  func testVoiceOverStepsOneDetent() throws {
    var draft = try Self.draft(Self.input(weightKg: 81.25))
    XCTAssertEqual(draft.step(.weight, by: 1, at: Self.now), .init(resetCrown: 81.5))
    XCTAssertEqual(draft.weightKg, 81.5)
    _ = draft.step(.weight, by: -1, at: Self.now)
    _ = draft.step(.weight, by: -1, at: Self.now)
    XCTAssertEqual(draft.weightKg, 80.5)

    var reps = try Self.draft(Self.input(repetitions: 1))
    XCTAssertEqual(reps.step(.repetitions, by: -1, at: Self.now), .init(resetCrown: 1, hint: "Mindestens 1 Wdh."))
    var empty = try Self.draft(Self.input(repetitions: nil))
    _ = empty.step(.repetitions, by: 1, at: Self.now)
    XCTAssertEqual(empty.repetitions, 1)

    var bodyweight = try Self.draft(Self.input(kind: "bodyweightOnly", repetitions: 10))
    XCTAssertEqual(bodyweight.step(.weight, by: 1, at: Self.now), .init())
    XCTAssertEqual(bodyweight.turn(.weight, crown: 3, at: Self.now), .init())
  }

  // MARK: - Texte

  func testLabelsAndSpokenValuesPerKind() throws {
    let strength = try Self.draft(Self.input(weightKg: 82.5, repetitions: 7))
    XCTAssertEqual(strength.label(.weight), "Kg")
    XCTAssertEqual(strength.label(.repetitions), "Wdh.")
    XCTAssertEqual(strength.text(.weight), "82,5")
    XCTAssertEqual(strength.accessibilityLabel(.weight), "Gewicht")
    XCTAssertEqual(strength.accessibilityValue(.weight), "82,5 Kilogramm")
    XCTAssertEqual(strength.accessibilityLabel(.repetitions), "Wiederholungen")
    XCTAssertEqual(strength.accessibilityValue(.repetitions), "7")

    let loaded = try Self.draft(Self.input(kind: "bodyweightLoaded", weightKg: nil))
    XCTAssertEqual(loaded.label(.weight), "+Kg")
    XCTAssertEqual(loaded.accessibilityLabel(.weight), "Zusatzgewicht")
    XCTAssertEqual(loaded.accessibilityValue(.weight), "kein Wert")

    let assisted = try Self.draft(Self.input(kind: "assisted", unit: "lbs"))
    XCTAssertEqual(assisted.label(.weight), "Unterst. Lbs")
    XCTAssertEqual(assisted.accessibilityLabel(.weight), "Unterstützung")

    XCTAssertEqual(strength.previousLine, "zuletzt 80 × 8")
    XCTAssertEqual(GainerWatchSetDraft.format(82.25), "82,25")
    XCTAssertEqual(GainerWatchSetDraft.format(10_000), "10000")
    XCTAssertEqual(GainerWatchSetDraft.format(176.00000000000003), "176")
  }

  // MARK: - Übernahmeregel

  func testANewSetStartsWithThePhoneValues() throws {
    var current = try Self.draft()
    _ = current.turn(.repetitions, crown: 6, at: Self.now)
    let next = GainerWatchSetDraft.adopting(
      current, state: Self.state(setId: "s4", input: Self.input(weightKg: 82.5, repetitions: 8)))
    XCTAssertEqual(next?.setId, "s4")
    XCTAssertEqual(next?.weightKg, 82.5)
    XCTAssertEqual(next?.repetitions, 8)
    XCTAssertNil(next?.editedAt)
  }

  func testWithoutATurnTheDraftFollowsEveryPhoneValue() throws {
    let current = try Self.draft()
    let next = try XCTUnwrap(
      GainerWatchSetDraft.adopting(current, state: Self.state(input: Self.input(repetitions: 9))))
    XCTAssertEqual(next.repetitions, 9)
    XCTAssertEqual(next.revision, current.revision + 1, "die Krone setzt neu an")
  }

  func testATurnKeepsItsValuesAgainstOlderPhoneChanges() throws {
    var current = try Self.draft(Self.input(changedAt: Self.now.addingTimeInterval(-60)))
    _ = current.turn(.repetitions, crown: 7, at: Self.now)
    for changedAt in [nil, Self.now.addingTimeInterval(-1)] {
      let next = try XCTUnwrap(
        GainerWatchSetDraft.adopting(
          current, state: Self.state(input: Self.input(repetitions: 9, changedAt: changedAt))))
      XCTAssertEqual(next.repetitions, 7)
      XCTAssertEqual(next.editedAt, Self.now)
      XCTAssertEqual(next.revision, current.revision)
    }
  }

  func testANewerOrSimultaneousPhoneChangeReplacesTheTurn() throws {
    var current = try Self.draft()
    _ = current.turn(.repetitions, crown: 7, at: Self.now)
    for changedAt in [Self.now, Self.now.addingTimeInterval(5)] {
      let next = try XCTUnwrap(
        GainerWatchSetDraft.adopting(
          current, state: Self.state(input: Self.input(repetitions: 9, changedAt: changedAt))))
      XCTAssertEqual(next.repetitions, 9)
      XCTAssertNil(next.editedAt)
      XCTAssertEqual(next.revision, current.revision + 1)
    }
  }

  func testAUnitChangeKeepsTheValuesAndResetsTheCrown() throws {
    var current = try Self.draft()
    _ = current.turn(.weight, crown: 82, at: Self.now)
    let next = try XCTUnwrap(
      GainerWatchSetDraft.adopting(current, state: Self.state(input: Self.input(unit: "lbs"))))
    XCTAssertEqual(next.weightKg, 82)
    XCTAssertEqual(next.unit, .lbs)
    XCTAssertEqual(next.revision, current.revision + 1)
  }

  func testWithoutSetInputOrOutsideStrengthThereIsNoDraft() throws {
    let current = try Self.draft()
    XCTAssertNil(GainerWatchSetDraft.adopting(current, state: Self.state(input: nil)))
    var cardio = Self.state(input: Self.input())
    cardio.kind = .cardio
    XCTAssertNil(GainerWatchSetDraft.adopting(current, state: cardio))
    XCTAssertNil(
      GainerWatchSetDraft.adopting(current, state: Self.state(input: Self.input(kind: "timed"))))
  }

  func testAHintSurvivesANewStateOfTheSameSet() throws {
    var current = try Self.draft(Self.input(repetitions: 1))
    _ = current.turn(.repetitions, crown: 0, at: Self.now)
    let next = GainerWatchSetDraft.adopting(current, state: Self.state(input: Self.input(repetitions: 1)))
    XCTAssertEqual(next?.hint?.text, "Mindestens 1 Wdh.")
  }
}
