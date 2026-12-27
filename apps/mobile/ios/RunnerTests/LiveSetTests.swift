import XCTest
@testable import Runner

/// Werte, Schritte und Übernahmeregel der Bedienzeile in der Live-Aktivität (#1188).
final class LiveSetEntryTests: XCTestCase {
  private static let now = Date(timeIntervalSince1970: 1_800_000_000)
  private static let nowMs: Int64 = 1_800_000_000_000

  private static func entry(
    kind: String = "strength", unit: String = "kg", weightKg: Double? = 80,
    repetitions: Int? = 8, seconds: Int? = nil, meters: Int? = nil, changedAtMs: Int64? = nil,
    setId: String = "s2"
  ) -> GainerLiveSetEntry {
    GainerLiveSetEntry(
      setId: setId,
      input: GainerWatchSetInput(
        exerciseKind: kind, weightUnit: unit, weightKg: weightKg, repetitions: repetitions,
        durationSeconds: seconds, distanceMeters: meters, valuesChangedAtMs: changedAtMs))
  }

  func testStepsChangeTheShownValues() throws {
    var entry = Self.entry()
    XCTAssertTrue(entry.step(.weight, up: true, at: Self.now))
    XCTAssertTrue(entry.step(.repetitions, up: false, at: Self.now))
    let values = try XCTUnwrap(entry.values)
    XCTAssertEqual(values.weightKg, 82.5)
    XCTAssertEqual(values.repetitions, 7)
    XCTAssertEqual(values.editedAtMs, Self.nowMs)
  }

  func testWithoutAStepTheValuesCarryNoTime() throws {
    XCTAssertNil(try XCTUnwrap(Self.entry().values).editedAtMs)
  }

  func testPoundsStepByFive() throws {
    var entry = Self.entry(unit: "lbs", weightKg: 100 / GainerWatchSetDraft.poundsPerKilogram)
    XCTAssertTrue(entry.step(.weight, up: true, at: Self.now))
    XCTAssertEqual(try XCTUnwrap(entry.draft).text(.weight), "105")
  }

  func testStepsStopAtTheLimits() {
    var one = Self.entry(weightKg: 1, repetitions: 1)
    XCTAssertFalse(one.step(.repetitions, up: false, at: Self.now))
    XCTAssertTrue(one.step(.weight, up: false, at: Self.now))
    XCTAssertEqual(one.input.weightKg, 0)
    XCTAssertFalse(one.step(.weight, up: false, at: Self.now))

    var top = Self.entry(weightKg: 9_999, repetitions: 10_000)
    XCTAssertFalse(top.step(.repetitions, up: true, at: Self.now))
    XCTAssertTrue(top.step(.weight, up: true, at: Self.now))
    XCTAssertEqual(top.input.weightKg, 10_000)

    // Unter der kleinsten Stufe senkt „−“ nicht auf einen höheren Wert.
    var short = Self.entry(kind: "duration", weightKg: nil, repetitions: nil, seconds: 3)
    XCTAssertFalse(short.step(.duration, up: false, at: Self.now))
    XCTAssertEqual(short.input.durationSeconds, 3)
  }

  func testKindsOfferTheirOwnFields() throws {
    var hold = Self.entry(kind: "duration", weightKg: nil, repetitions: nil, seconds: 30)
    XCTAssertTrue(hold.step(.duration, up: true, at: Self.now))
    XCTAssertFalse(hold.step(.weight, up: true, at: Self.now), "auf Zeit ohne Gewicht")
    XCTAssertEqual(try XCTUnwrap(hold.values).durationSeconds, 35)

    // Beim Tragen bleibt eine vorhandene Dauer erhalten, geändert werden die Meter.
    var carry = Self.entry(kind: "carry", weightKg: 32, repetitions: nil, seconds: 40, meters: 40)
    XCTAssertTrue(carry.step(.distance, up: true, at: Self.now))
    let values = try XCTUnwrap(carry.values)
    XCTAssertEqual(values.distanceMeters, 45)
    XCTAssertEqual(values.durationSeconds, 40)
    XCTAssertEqual(values.weightKg, 32)

    // Zusatzgewicht ist freiwillig; der erste Schritt beginnt bei der Stufe.
    var loaded = Self.entry(kind: "bodyweightLoaded", weightKg: nil)
    XCTAssertTrue(loaded.isComplete)
    XCTAssertFalse(loaded.step(.weight, up: false, at: Self.now))
    XCTAssertTrue(loaded.step(.weight, up: true, at: Self.now))
    XCTAssertEqual(loaded.input.weightKg, 2.5)
  }

  func testIncompleteOrUnknownSetsSendNothing() {
    XCTAssertNil(Self.entry(weightKg: nil).values)
    XCTAssertNil(Self.entry(repetitions: nil).values)
    XCTAssertNil(Self.entry(kind: "future").values)
    XCTAssertNil(Self.entry(unit: "stone").values)
  }

  func testTheLaterChangeWins() {
    var shown = Self.entry()
    XCTAssertTrue(shown.step(.weight, up: true, at: Self.now))

    // Derselbe Satz ohne oder mit älterer Änderung am iPhone behält die Anpassung.
    XCTAssertEqual(Self.entry().adopting(shown).input.weightKg, 82.5)
    let older = Self.entry(weightKg: 90, changedAtMs: Self.nowMs - 1).adopting(shown)
    XCTAssertEqual(older.input.weightKg, 82.5)
    XCTAssertEqual(older.editedAtMs, Self.nowMs)

    // Gleichzeitig oder später gilt das iPhone.
    for changedAt in [Self.nowMs, Self.nowMs + 1] {
      let next = Self.entry(weightKg: 90, changedAtMs: changedAt).adopting(shown)
      XCTAssertEqual(next.input.weightKg, 90)
      XCTAssertNil(next.editedAtMs)
    }

    // Ein anderer Satz oder eine getauschte Übung beginnt mit den Startwerten.
    XCTAssertEqual(Self.entry(setId: "s3").adopting(shown).input.weightKg, 80)
    XCTAssertEqual(Self.entry(kind: "assisted").adopting(shown).input.weightKg, 80)
    XCTAssertEqual(Self.entry().adopting(nil).input.weightKg, 80)
  }

  func testStateSurvivesEncoding() throws {
    var entry = Self.entry()
    XCTAssertTrue(entry.step(.weight, up: true, at: Self.now))
    let data = try JSONEncoder().encode(entry)
    XCTAssertEqual(try JSONDecoder().decode(GainerLiveSetEntry.self, from: data), entry)
  }

  func testVoiceOverNamesValueAndEffect() throws {
    let draft = try XCTUnwrap(Self.entry().draft)
    XCTAssertEqual(
      GainerLiveSetEntry.stepLabel(draft, .weight, up: false), "Gewicht verringern, 80 Kilogramm")
    XCTAssertEqual(
      GainerLiveSetEntry.stepLabel(draft, .repetitions, up: true), "Wiederholungen erhöhen, 8")
    XCTAssertEqual(
      GainerLiveSetEntry.doneLabel(draft, exercise: "Bankdrücken", position: 2, count: 4),
      "Satz 2 von 4 erledigt, Bankdrücken, 80 Kilogramm, 8 Wiederholungen")
  }
}

/// Weg von „Satz erledigt“ zu Dart und zurück (#1188).
@MainActor
final class LiveSetCommandTests: XCTestCase {
  private static let values = GainerWatchSetValues(weightKg: 80, repetitions: 8)

  private var now = Date(timeIntervalSince1970: 1_800_000_000)

  private func makeCenter(timeout: TimeInterval = 5) -> GainerLiveSetCommandCenter {
    GainerLiveSetCommandCenter(timeout: timeout, now: { [unowned self] in self.now })
  }

  func testDartTakesAndConfirmsTheCommand() async {
    let center = makeCenter()
    var taken: [GainerLiveSetCommand] = []
    center.onAvailable = {
      taken = center.take()
      taken.forEach { center.finish($0.id, confirmed: true) }
    }
    let outcome = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
    XCTAssertEqual(outcome, .confirmed)
    XCTAssertEqual(taken.map(\.setId), ["s2"])
    XCTAssertEqual(taken.first?.sessionId, "w1")
    XCTAssertEqual(taken.first?.values, Self.values)
    XCTAssertEqual(taken.first?.expiresAt, now.addingTimeInterval(5))
    XCTAssertTrue(center.take().isEmpty)
  }

  func testWithoutDartTheCommandExpiresForGood() async {
    let center = makeCenter(timeout: 0.05)
    let outcome = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
    XCTAssertEqual(outcome, .unconfirmed)
    XCTAssertTrue(center.take().isEmpty, "ein verfallener Befehl darf später nicht wirken")
  }

  func testFailedSaveIsNotConfirmed() async {
    let center = makeCenter()
    center.onAvailable = {
      center.take().forEach { center.finish($0.id, confirmed: false) }
    }
    let outcome = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
    XCTAssertEqual(outcome, .unconfirmed)
  }

  func testSecondTapIsIgnoredWhileRunningAndShortlyAfter() async {
    let center = makeCenter()
    var second: GainerLiveSetCommandCenter.Outcome?
    center.onAvailable = {
      Task { @MainActor in
        second = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
        center.take().forEach { center.finish($0.id, confirmed: true) }
      }
    }
    let first = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
    XCTAssertEqual(first, .confirmed)
    XCTAssertEqual(second, .ignored)

    // Die Karte zeigt schon Satz 3; der Doppeltipp darf ihn nicht treffen.
    center.onAvailable = {
      center.take().forEach { center.finish($0.id, confirmed: true) }
    }
    now = now.addingTimeInterval(0.4)
    let early = await center.submit(sessionId: "w1", setId: "s3", values: Self.values)
    XCTAssertEqual(early, .ignored)
    now = now.addingTimeInterval(0.6)
    let later = await center.submit(sessionId: "w1", setId: "s3", values: Self.values)
    XCTAssertEqual(later, .confirmed)
  }

  func testOnlyTheSetOfTheRunningCommandIsLocked() async {
    let center = makeCenter()
    var locked: [Bool] = []
    center.onAvailable = {
      locked = [("w1", "s2"), ("w1", "s3"), ("w2", "s2")].map {
        center.isCompleting(sessionId: $0.0, setId: $0.1)
      }
      center.take().forEach { center.finish($0.id, confirmed: false) }
    }
    XCTAssertFalse(center.isCompleting(sessionId: "w1", setId: "s2"))
    _ = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
    XCTAssertEqual(locked, [true, false, false])
    XCTAssertFalse(center.isCompleting(sessionId: "w1", setId: "s2"))
  }

  func testSignOutDropsWaitingCommands() async {
    let center = makeCenter()
    center.onAvailable = { center.cancelAll() }
    let outcome = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
    XCTAssertEqual(outcome, .unconfirmed)
    XCTAssertTrue(center.take().isEmpty)
  }

  func testLateOrUnknownResultsChangeNothing() async {
    let center = makeCenter(timeout: 0.05)
    var id = ""
    center.onAvailable = { id = center.take().first?.id ?? "" }
    let outcome = await center.submit(sessionId: "w1", setId: "s2", values: Self.values)
    XCTAssertEqual(outcome, .unconfirmed)
    center.finish(id, confirmed: true)
    center.finish("unknown", confirmed: true)
  }
}
