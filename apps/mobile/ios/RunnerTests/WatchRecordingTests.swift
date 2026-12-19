import XCTest

@testable import Runner

/// Aufzeichnung auf der Uhr (#845) mit synthetischen Orten am Nullpunkt (0° N, 0° O), keine
/// echten Standortdaten. Am Äquator sind 0,00001° Breite etwa 1,1 m.
final class WatchRecordingTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)
  private let id = "6F9619FF-8B86-D011-B42D-00C04FC964FF"

  private func recording(_ activity: String = "Running", track: Bool = true) -> GainerWatchRecording {
    GainerWatchRecording(id: id, activityType: activity, startedAt: start, trackRecorded: track)
  }

  /// Ort [meters] nördlich des Nullpunkts nach [seconds] Sekunden.
  private func fix(meters: Double, seconds: Double, accuracy: Double = 5) -> GpsFix {
    GpsFix(
      latitude: meters / 111_195.0, longitude: 0, horizontalAccuracy: accuracy, altitude: 0,
      verticalAccuracy: -1, speed: -1, timestamp: start.addingTimeInterval(seconds))
  }

  private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

  func testStartIsRoundedToSeconds() {
    let value = GainerWatchRecording(
      id: id, activityType: "Running", startedAt: start.addingTimeInterval(0.7), trackRecorded: true)
    XCTAssertEqual(value.startedAtMs, 1_800_000_000_000)
    XCTAssertEqual(value.checkpointAtMs, value.startedAtMs)
  }

  func testFilterDropsInaccurateFixes() {
    var value = recording()
    XCTAssertFalse(value.receive(fix(meters: 0, seconds: 1, accuracy: 40)))
    XCTAssertEqual(value.pointCount, 0)
    XCTAssertEqual(value.latestAccuracyMeters, 40)
    XCTAssertTrue(value.receive(fix(meters: 0, seconds: 2)))
    XCTAssertEqual(value.pointCount, 1)
  }

  func testWithoutTrackKeepsOnlyAccuracy() {
    var value = recording(track: false)
    XCTAssertFalse(value.receive(fix(meters: 0, seconds: 1)))
    XCTAssertEqual(value.pointCount, 0)
    XCTAssertEqual(value.latestFixAtMs, value.startedAtMs + 1000)
  }

  func testPauseAddsNoPointsAndStartsSegment() {
    var value = recording()
    value.receive(fix(meters: 0, seconds: 1))
    value.receive(fix(meters: 10, seconds: 4))
    value.pause(at: at(5))
    XCTAssertFalse(value.receive(fix(meters: 210, seconds: 60)))
    value.resume(at: at(65))
    XCTAssertEqual(value.pauses, [[5, 65]])
    XCTAssertTrue(value.receive(fix(meters: 212, seconds: 66)))
    XCTAssertEqual(value.segmentStarts, [2])
    let live = GainerWatchLiveValues(recording: value, now: at(66))
    XCTAssertEqual(live.distanceMeters, 10, accuracy: 0.1)
  }

  func testShortPauseIsDropped() {
    var value = recording()
    value.pause(at: at(10.2))
    value.resume(at: at(10.8))
    XCTAssertEqual(value.pauses, [])
    XCTAssertFalse(value.isPaused)
  }

  func testFinishInPauseEndsAtPauseStartLikeIPhone() {
    var value = recording()
    value.pause(at: at(30))
    XCTAssertEqual(value.activeSeconds(at: at(50)), 30)
    value.finish(at: at(90))
    XCTAssertEqual(value.pauses, [])
    XCTAssertEqual(value.endedAtMs, value.startedAtMs + 30_000)
    XCTAssertEqual(value.activeSeconds(at: at(500)), 30)
    XCTAssertFalse(value.isLongEnough(at: at(500)))
  }

  /// Review #845 C1: Abbruch kurz nach dem Fortsetzen, die Pause liegt nach der letzten Sicherung.
  func testInterruptionAfterResumeDropsPausesAfterEnd() {
    var value = recording()
    value.pause(at: at(40))
    value.resume(at: at(50))
    value.markCheckpoint(at: at(100))
    value.pause(at: at(103))
    value.resume(at: at(108))
    value.finishAfterInterruption()
    XCTAssertEqual(value.endedAtMs, value.startedAtMs + 100_000)
    XCTAssertEqual(value.pauses, [[40, 50]])
  }

  func testFinishCapsDurationAndPauseCount() {
    var value = recording()
    for index in 0..<GainerWatchRecording.maxPauses + 1 {
      value.pause(at: at(Double(index * 10 + 1)))
      value.resume(at: at(Double(index * 10 + 5)))
    }
    XCTAssertEqual(value.pauses.count, GainerWatchRecording.maxPauses)
    XCTAssertFalse(value.canPause)
    value.pause(at: at(5000))
    XCTAssertFalse(value.isPaused)
    value.finish(at: at(30 * 60 * 60))
    XCTAssertEqual(value.endedAtMs, value.startedAtMs + GainerWatchRecording.maxDurationMs)
  }

  func testInterruptedRecordingEndsAtCheckpoint() {
    var value = recording()
    value.markCheckpoint(at: at(1900))
    value.finishAfterInterruption()
    XCTAssertEqual(value.endedAtMs, value.startedAtMs + 1_900_000)
    XCTAssertTrue(value.isLongEnough(at: at(5000)))
  }

  func testHeartRateIgnoresPausesAndImplausibleValues() {
    var value = recording()
    value.receive(bpm: 120, at: at(5))
    value.receive(bpm: 300, at: at(6))
    value.receive(bpm: 125, at: at(5))
    value.pause(at: at(7))
    value.receive(bpm: 110, at: at(8))
    XCTAssertEqual(value.heartRate, [[5000, 120]])
  }

  func testJsonRoundTripKeepsColumnsAndNullAltitudes() throws {
    var value = recording()
    value.receive(fix(meters: 0, seconds: 1))
    value.receive(energyKcal: 12.5, distanceMeters: nil)
    value.finish(at: at(120))
    let data = try JSONEncoder().encode(value)
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    XCTAssertEqual(json["schemaVersion"] as? Int, 1)
    XCTAssertEqual((json["altitudesDm"] as? [Any])?.count, 1)
    XCTAssertTrue((json["altitudesDm"] as? [Any])?.first is NSNull)
    XCTAssertEqual(try JSONDecoder().decode(GainerWatchRecording.self, from: data), value)
  }

  func testInvalidIdIsInconsistent() {
    var value = recording()
    value.id = "../outside"
    XCTAssertFalse(value.isConsistent)
  }

  func testLivePaceFromLastTwoHundredMeters() {
    var value = recording()
    // 10 m alle 3 s: 300 m in 90 s, Tempo 5:00 /km.
    for step in 0...30 { value.receive(fix(meters: Double(step) * 10, seconds: Double(step) * 3)) }
    let live = GainerWatchLiveValues(recording: value, now: at(91))
    XCTAssertEqual(live.distanceMeters, 300, accuracy: 0.5)
    XCTAssertEqual(try XCTUnwrap(live.paceSecondsPerKm), 300, accuracy: 1)
    XCTAssertEqual(GainerWatchRecordingText.pace(live.paceSecondsPerKm), "5:00")
    XCTAssertNil(live.speedKmh)
  }

  func testLivePaceIsStaleAfterTenSeconds() {
    var value = recording()
    for step in 0...30 { value.receive(fix(meters: Double(step) * 10, seconds: Double(step) * 3)) }
    XCTAssertNil(GainerWatchLiveValues(recording: value, now: at(101)).paceSecondsPerKm)
  }

  func testLiveSpeedOnBike() {
    var value = recording("OutdoorCycling")
    // 20 m je Sekunde: 72 km/h.
    for step in 0...20 { value.receive(fix(meters: Double(step) * 20, seconds: Double(step))) }
    let live = GainerWatchLiveValues(recording: value, now: at(20))
    XCTAssertEqual(try XCTUnwrap(live.speedKmh), 72, accuracy: 0.5)
    XCTAssertEqual(GainerWatchRecordingText.speed(live.speedKmh), "72,0")
    XCTAssertNil(live.paceSecondsPerKm)
  }

  func testGpsLevels() {
    let now: Int64 = 100_000
    XCTAssertEqual(GainerWatchGpsLevel.of(accuracy: nil, fixAtMs: nil, nowMs: now), .searching)
    XCTAssertEqual(GainerWatchGpsLevel.of(accuracy: 6, fixAtMs: now, nowMs: now), .good)
    XCTAssertEqual(GainerWatchGpsLevel.of(accuracy: 18, fixAtMs: now, nowMs: now), .weak)
    XCTAssertEqual(GainerWatchGpsLevel.of(accuracy: 30, fixAtMs: now, nowMs: now), .searching)
    XCTAssertEqual(GainerWatchGpsLevel.of(accuracy: 6, fixAtMs: now - 11_000, nowMs: now), .searching)
  }

  func testPaceAndDistanceText() {
    XCTAssertEqual(GainerWatchRecordingText.pace(312), "5:12")
    XCTAssertEqual(GainerWatchRecordingText.pace(nil), "–")
    XCTAssertEqual(GainerWatchRecordingText.kilometers(4210), "4,21")
    XCTAssertEqual(GainerWatchRecordingText.kilometers(2), "–")
  }

  func testScreenWithoutTrackShowsDashesAndDurationSummary() {
    var value = recording(track: false)
    value.finish(at: at(1452))
    let screen = GainerWatchRecordingScreen.make(recording: value, heartRate: nil, now: at(2000))
    XCTAssertNil(screen.gps)
    XCTAssertEqual(screen.distanceText, "–")
    XCTAssertEqual(screen.tempoText, "–")
    XCTAssertEqual(screen.summaryValue.value, "24:12")
    XCTAssertEqual(screen.summaryLine, "")
  }

  func testScreenSummaryWithTrackShowsDistanceAndAverage() {
    var value = recording()
    for step in 0...30 { value.receive(fix(meters: Double(step) * 10, seconds: Double(step) * 3)) }
    value.finish(at: at(90))
    let screen = GainerWatchRecordingScreen.make(recording: value, heartRate: 142, now: at(90))
    XCTAssertEqual(screen.summaryValue.value, "0,3")
    XCTAssertEqual(screen.summaryLine, "1:30 · Ø 5:00 /km")
    XCTAssertEqual(screen.tempoText, "–")
  }
}

/// Dateien der Uhr (#845) in einem eigenen Temp-Ordner.
final class WatchRecordingStoreTests: XCTestCase {
  private var directory: URL!
  private var store: WatchRecordingStore!
  private let id = "6F9619FF-8B86-D011-B42D-00C04FC964FF"

  override func setUp() {
    super.setUp()
    directory = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    store = WatchRecordingStore(directory: directory)
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: directory)
    super.tearDown()
  }

  private func recording() -> GainerWatchRecording {
    GainerWatchRecording(
      id: id, activityType: "Walking", startedAt: Date(timeIntervalSince1970: 1_800_000_000),
      trackRecorded: false)
  }

  func testSaveLoadAndDeleteUseLowercasedId() throws {
    XCTAssertTrue(store.save(recording()))
    XCTAssertEqual(store.loadAll().map(\.id), [id])
    XCTAssertEqual(
      store.fileURL(for: id)?.lastPathComponent, "6f9619ff-8b86-d011-b42d-00c04fc964ff.json")
    store.delete(id.lowercased())
    XCTAssertEqual(store.loadAll(), [])
  }

  func testUnreadableFilesAreSkippedAndKept() throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let broken = directory.appendingPathComponent("broken.json")
    try Data("{".utf8).write(to: broken)
    XCTAssertTrue(store.save(recording()))
    XCTAssertEqual(store.loadAll().count, 1)
    XCTAssertTrue(FileManager.default.fileExists(atPath: broken.path))
  }

  func testSaveRejectsIdThatIsNoUuid() {
    var value = recording()
    value.id = "../outside"
    XCTAssertFalse(store.save(value))
  }
}
