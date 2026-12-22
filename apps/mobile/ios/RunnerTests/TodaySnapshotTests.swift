import XCTest

@testable import Runner

final class TodaySnapshotTests: XCTestCase {
  private let berlin = TimeZone(identifier: "Europe/Berlin")!

  private func date(_ iso: String) -> Date {
    ISO8601DateFormatter().date(from: iso)!
  }

  /// Sieben Tage ab dem 22. Oktober 2026; am 25. endet die Sommerzeit.
  private func snapshot(schemaVersion: Int = 1) -> GainerTodaySnapshot {
    GainerTodaySnapshot(
      schemaVersion: schemaVersion, generation: 3,
      updatedAtUtcEpochMilliseconds: 1_800_000_000_000, valuesVisible: true,
      days: (22...28).map { .init(localDate: "2026-10-\($0)", planText: "Plan \($0)") },
      energyTargetKcal: 2_400, energyEatenKcal: 2_120,
      proteinTargetGrams: 180, proteinEatenGrams: 140, proteinComplete: true
    )
  }

  private func values(
    target: Int? = 2_400, eaten: Int = 2_120, proteinTarget: Int? = 180, protein: Int? = 140,
    complete: Bool = true
  ) -> GainerTodayValues {
    GainerTodayValues(
      weekDone: nil, weekGoal: nil, energyTargetKcal: target, energyEatenKcal: eaten,
      proteinTargetGrams: proteinTarget, proteinEatenGrams: protein, proteinComplete: complete
    )
  }

  func testUnreadableDataIsNoSnapshot() throws {
    let encoder = JSONEncoder()
    XCTAssertNil(GainerTodaySnapshot.decode(nil))
    XCTAssertNil(GainerTodaySnapshot.decode(Data("{\"schemaVersion\":1".utf8)))
    XCTAssertNil(GainerTodaySnapshot.decode(try encoder.encode(snapshot(schemaVersion: 2))))
    XCTAssertEqual(GainerTodaySnapshot.decode(try encoder.encode(snapshot())), snapshot())
  }

  func testHiddenSnapshotMustNotCarryValues() {
    var hidden = GainerTodaySnapshot(
      schemaVersion: 1, generation: 1, updatedAtUtcEpochMilliseconds: 1, valuesVisible: false,
      days: []
    )
    XCTAssertTrue(hidden.isValid)
    XCTAssertEqual(GainerTodayContent.at(Date(), snapshot: hidden), .hidden)
    hidden.energyEatenKcal = 100
    XCTAssertFalse(hidden.isValid)
  }

  func testOnlyTheFirstDayShowsValues() {
    func content(_ iso: String) -> GainerTodayContent {
      .at(date(iso), snapshot: snapshot(), timeZone: berlin)
    }
    guard case .today(let plan, let values) = content("2026-10-22T21:59:59Z") else {
      return XCTFail("Der erste Tag zeigt Werte")
    }
    XCTAssertEqual(plan.text, "Plan 22")
    XCTAssertEqual(values.energyLine, "280 kcal übrig")
    XCTAssertEqual(content("2026-10-22T22:00:00Z"), .plan(.init(text: "Plan 23")))
    XCTAssertEqual(content("2026-10-28T22:59:59Z"), .plan(.init(text: "Plan 28")))
    XCTAssertEqual(content("2026-10-28T23:00:00Z"), .openApp)
    XCTAssertEqual(content("2026-10-21T21:59:59Z"), .openApp, "Uhr zurückgestellt")
  }

  func testTheDayFollowsTheTimeZoneOfTheDevice() {
    let now = date("2026-10-22T20:00:00Z")
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    XCTAssertEqual(
      GainerTodayContent.at(now, snapshot: snapshot(), timeZone: tokyo),
      .plan(.init(text: "Plan 23"))
    )
  }

  func testTimelineChangesAtEveryLocalMidnightAndEndsWithOpenApp() {
    let now = date("2026-10-22T08:00:00Z")
    let timeline = GainerTodayContent.timeline(from: now, snapshot: snapshot(), timeZone: berlin)
    XCTAssertEqual(
      timeline.map(\.date),
      [
        now,
        date("2026-10-22T22:00:00Z"), date("2026-10-23T22:00:00Z"), date("2026-10-24T22:00:00Z"),
        // Ab hier Winterzeit.
        date("2026-10-25T23:00:00Z"), date("2026-10-26T23:00:00Z"), date("2026-10-27T23:00:00Z"),
        date("2026-10-28T23:00:00Z"),
      ]
    )
    XCTAssertEqual(timeline[6].content, .plan(.init(text: "Plan 28")))
    XCTAssertEqual(timeline.last?.content, .openApp)
    XCTAssertEqual(GainerTodayContent.timeline(from: now, snapshot: nil).count, 1)
  }

  func testEnergyAroundTheTarget() {
    XCTAssertEqual(values(eaten: 2_399).energyLine, "1 kcal übrig")
    XCTAssertEqual(values(eaten: 2_400).energyLine, "0 kcal übrig")
    XCTAssertEqual(values(eaten: 2_400).energyFraction, 1)
    XCTAssertEqual(values(eaten: 2_520).energyLine, "120 kcal über Ziel")
    XCTAssertEqual(values(eaten: 2_520).energyFraction, 1)
    XCTAssertEqual(values(eaten: 0).energyLine, "2.400 kcal übrig")
    XCTAssertEqual(values(eaten: 0).energyFraction, 0)
    let withoutTarget = values(target: nil, eaten: 1_264)
    XCTAssertEqual(withoutTarget.energyLine, "1.264 kcal gegessen")
    XCTAssertEqual(withoutTarget.energyFraction, 0)
  }

  func testProteinAroundTheTarget() {
    XCTAssertEqual(values(protein: 179).proteinRest, "Protein 1 g offen")
    XCTAssertEqual(values(protein: 180).proteinRest, "Protein erreicht")
    XCTAssertEqual(values(protein: 200).proteinRest, "Protein erreicht")
    XCTAssertEqual(values(protein: 200).proteinFraction, 1)
    XCTAssertEqual(values(proteinTarget: nil).proteinRest, "Protein 140 g")
    XCTAssertNil(values(proteinTarget: nil).proteinFraction)
    // Eine Teilsumme ergibt keinen Rest.
    XCTAssertEqual(values(complete: false).proteinRest, "Protein 140 / 180 g")
    XCTAssertEqual(values(protein: nil, complete: false).proteinRest, "Protein nicht erfasst")
  }

  func testVoiceOverReadsOneSentencePerValue() {
    XCTAssertEqual(
      GainerTodayContent.today(.init(text: "Beine"), values()).accessibilityLabel(includingWeek: false),
      "Heute: Beine. 280 Kilokalorien übrig. Protein 140 von 180 Gramm."
    )
    XCTAssertEqual(
      GainerTodayContent.sample.accessibilityLabel(includingWeek: true),
      "Heute: Beine. 280 Kilokalorien übrig. Protein 140 von 180 Gramm. Woche 2 von 4."
    )
    XCTAssertEqual(
      GainerTodayContent.plan(.init(text: "Als Nächstes: Beine")).accessibilityLabel(includingWeek: false),
      "Als Nächstes: Beine."
    )
    XCTAssertEqual(
      GainerTodayContent.plan(.init(text: "Beine · erledigt")).accessibilityLabel(includingWeek: false),
      "Heute: Beine, erledigt."
    )
  }
}
