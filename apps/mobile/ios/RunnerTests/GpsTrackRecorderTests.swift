import CoreLocation
import Flutter
import UIKit
import XCTest
@testable import Runner

/// GPS-Aufzeichnung (#823) mit synthetischen Orten am Nullpunkt (0° N, 0° O), keine echten
/// Standortdaten. Am Äquator sind 0,00001° Breite etwa 1,1 m.
final class GpsTrackRecorderTests: XCTestCase {
  private let startMs: Int64 = 1_800_000_000_000
  private let sessionId = "6F9619FF-8B86-D011-B42D-00C04FC964FF"
  private let origin = GpsTrackPoint(offsetMs: 0, latitudeE6: 0, longitudeE6: 0, altitudeDm: nil)

  private func fix(
    latitude: Double,
    longitude: Double = 0,
    seconds: Double,
    accuracy: Double = 5,
    altitude: Double = 0,
    verticalAccuracy: Double = -1,
    speed: Double = 2
  ) -> GpsFix {
    GpsFix(
      latitude: latitude,
      longitude: longitude,
      horizontalAccuracy: accuracy,
      altitude: altitude,
      verticalAccuracy: verticalAccuracy,
      speed: speed,
      timestamp: Date(timeIntervalSince1970: Double(startMs) / 1000 + seconds)
    )
  }

  private func point(
    _ fix: GpsFix,
    last: GpsTrackPoint? = nil,
    cycling: Bool = false,
    startsSegment: Bool = false,
    notBeforeMs: Int64? = nil
  ) -> GpsTrackPoint? {
    GpsTrackFilter.point(
      for: fix,
      startedAtMs: startMs,
      notBeforeMs: notBeforeMs ?? startMs,
      last: last,
      cycling: cycling,
      startsSegment: startsSegment
    )
  }

  private func makeRecording(_ activityType: String = "Running", paused: Bool = false) -> GpsTrackRecording {
    GpsTrackRecording(
      sessionId: sessionId, activityType: activityType, startedAtMs: startMs, paused: paused, existing: nil)
  }

  private func temporaryStore() -> GpsTrackStore {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("gainer-gps-tests-" + UUID().uuidString, isDirectory: true)
    addTeardownBlock {
      try? FileManager.default.removeItem(at: directory)
    }
    return GpsTrackStore(directory: directory)
  }

  // MARK: - Filter

  func testFilterRejectsInaccurateOrInvalidFixes() {
    XCTAssertNotNil(point(fix(latitude: 0, seconds: 1, accuracy: 25)))
    XCTAssertNil(point(fix(latitude: 0, seconds: 1, accuracy: 25.1)))
    XCTAssertNil(point(fix(latitude: 0, seconds: 1, accuracy: -1)))
    XCTAssertNil(point(fix(latitude: .nan, seconds: 1)))
    XCTAssertNil(point(fix(latitude: 91, seconds: 1)))
  }

  func testFilterKeepsTheMinimumDistanceOnFootAndOnTheBike() {
    // 0,00004° ≈ 4,4 m, 0,00005° ≈ 5,6 m, 0,0001° ≈ 11,1 m.
    XCTAssertNil(point(fix(latitude: 0.00004, seconds: 2), last: origin))
    XCTAssertNotNil(point(fix(latitude: 0.00005, seconds: 2), last: origin))
    XCTAssertNil(point(fix(latitude: 0.00005, seconds: 2), last: origin, cycling: true))
    XCTAssertNotNil(point(fix(latitude: 0.0001, seconds: 2), last: origin, cycling: true))
    XCTAssertTrue(GpsTrackFilter.isCycling("OutdoorCycling"))
    XCTAssertFalse(GpsTrackFilter.isCycling("Hiking"))
  }

  func testFilterRejectsJumps() {
    // 0,001° ≈ 111 m: in 5 s 22 m/s, in 10 s 11 m/s.
    XCTAssertNil(point(fix(latitude: 0.001, seconds: 5), last: origin))
    XCTAssertNotNil(point(fix(latitude: 0.001, seconds: 10), last: origin))
    XCTAssertNotNil(point(fix(latitude: 0.001, seconds: 5), last: origin, cycling: true))
    // 0,0012° ≈ 133 m in 5 s: 27 m/s.
    XCTAssertNil(point(fix(latitude: 0.0012, seconds: 5), last: origin, cycling: true))
    // Der erste Punkt nach einer Pause beginnt ein neues Segment: Eine Fahrt in der Pause
    // ist kein Sprung (#823, Review Runde 1).
    XCTAssertNotNil(point(fix(latitude: 0.2, seconds: 900), last: origin, startsSegment: true))
    XCTAssertNotNil(point(fix(latitude: 0.001, seconds: 5), last: origin, startsSegment: true))
  }

  func testFilterNeedsTimeAfterTheLastPointTheStartAndTheResume() {
    let last = GpsTrackPoint(offsetMs: 10_000, latitudeE6: 0, longitudeE6: 0, altitudeDm: nil)
    XCTAssertNil(point(fix(latitude: 0.0001, seconds: 10), last: last))
    XCTAssertNil(point(fix(latitude: 0.0001, seconds: 9), last: last))
    XCTAssertNotNil(point(fix(latitude: 0.0001, seconds: 11), last: last))
    XCTAssertNil(point(fix(latitude: 0, seconds: -1)))
    // Orte vor dem Fortsetzen gehören in die Pause.
    XCTAssertNil(point(fix(latitude: 0, seconds: 30), notBeforeMs: startMs + 31_000))
    XCTAssertNotNil(point(fix(latitude: 0, seconds: 31), notBeforeMs: startMs + 31_000))
  }

  func testFilterRoundsValuesAndKeepsAltitudeOnlyWithGoodVerticalAccuracy() throws {
    let precise = try XCTUnwrap(
      point(
        fix(latitude: 1.23456789, longitude: -2.34567891, seconds: 1.2347, altitude: 12.34, verticalAccuracy: 15)
      ))
    XCTAssertEqual(precise.offsetMs, 1_235)
    XCTAssertEqual(precise.latitudeE6, 1_234_568)
    XCTAssertEqual(precise.longitudeE6, -2_345_679)
    XCTAssertEqual(precise.altitudeDm, 123)

    let noisy = try XCTUnwrap(point(fix(latitude: 0, seconds: 1, altitude: 12, verticalAccuracy: 15.1)))
    XCTAssertNil(noisy.altitudeDm)
    let invalid = try XCTUnwrap(point(fix(latitude: 0, seconds: 1, altitude: 12, verticalAccuracy: -1)))
    XCTAssertNil(invalid.altitudeDm)
    let low = try XCTUnwrap(point(fix(latitude: 0, seconds: 1, altitude: -0.06, verticalAccuracy: 0)))
    XCTAssertEqual(low.altitudeDm, -1)
    // Grenzen von Server und Health-Export: −500 bis 9.000 m.
    let high = try XCTUnwrap(point(fix(latitude: 0, seconds: 1, altitude: 9_000.1, verticalAccuracy: 3)))
    XCTAssertNil(high.altitudeDm)
    let deep = try XCTUnwrap(point(fix(latitude: 0, seconds: 1, altitude: -500.1, verticalAccuracy: 3)))
    XCTAssertNil(deep.altitudeDm)
  }

  // MARK: - Aufzeichnung

  func testPauseStoresNoPointsButKeepsTheLatestFixAndResumeStartsASegment() {
    var recording = makeRecording()
    XCTAssertTrue(recording.receive(fix(latitude: 0, seconds: 1)))
    recording.pause()
    XCTAssertFalse(recording.receive(fix(latitude: 0.0005, seconds: 20, accuracy: 7, speed: 3)))
    XCTAssertEqual(recording.buffer.count, 1)
    XCTAssertTrue(recording.isPaused)
    XCTAssertEqual(recording.latestHorizontalAccuracy, 7)
    XCTAssertEqual(recording.latestSpeed, 3)
    XCTAssertEqual(recording.latestAtMs, startMs + 20_000)

    recording.resume(nowMs: startMs + 60_000)
    XCTAssertFalse(recording.isPaused)
    // Ein zwischengespeicherter Ort aus der Pause zählt nicht.
    XCTAssertFalse(recording.receive(fix(latitude: 0.00001, seconds: 59)))
    // Der erste Punkt danach braucht keinen Mindestabstand (≈ 1 m), der nächste wieder.
    XCTAssertTrue(recording.receive(fix(latitude: 0.00001, seconds: 61)))
    XCTAssertFalse(recording.receive(fix(latitude: 0.00002, seconds: 62)))
    XCTAssertEqual(recording.buffer.offsetsMs, [1_000, 61_000])
  }

  func testInvalidAccuracyAndSpeedAreNotReportedAsLatest() {
    var recording = makeRecording()
    recording.receive(fix(latitude: 0, seconds: 1, accuracy: -1, speed: -1))
    XCTAssertNil(recording.latestHorizontalAccuracy)
    XCTAssertNil(recording.latestSpeed)
    XCTAssertEqual(recording.latestAtMs, startMs + 1_000)
  }

  func testRecordingAsksForASaveEveryTenPoints() {
    var recording = makeRecording("Walking")
    for index in 0..<9 {
      recording.receive(fix(latitude: Double(index) * 0.0001, seconds: Double(index + 1) * 5))
    }
    XCTAssertEqual(recording.buffer.count, 9)
    XCTAssertFalse(recording.needsSave)
    recording.receive(fix(latitude: 0.0009, seconds: 50))
    XCTAssertEqual(recording.buffer.count, 10)
    XCTAssertTrue(recording.needsSave)
    recording.markSaved()
    XCTAssertFalse(recording.needsSave)
  }

  func testAnotherStartTimeShiftsTheStoredOffsets() {
    var buffer = GpsTrackBuffer(
      sessionId: sessionId, activityType: "Running", startedAtUtcEpochMilliseconds: startMs, paused: false)
    buffer.append(GpsTrackPoint(offsetMs: 1_000, latitudeE6: 0, longitudeE6: 0, altitudeDm: nil))
    buffer.append(GpsTrackPoint(offsetMs: 5_000, latitudeE6: 100, longitudeE6: 0, altitudeDm: 20))
    let later = GpsTrackRecording(
      sessionId: sessionId, activityType: "Running", startedAtMs: startMs + 2_000, paused: true, existing: buffer)
    XCTAssertEqual(later.buffer.offsetsMs, [3_000])
    XCTAssertEqual(later.buffer.altitudesDm, [20])
    XCTAssertTrue(later.isPaused)
  }

  // MARK: - Puffer

  func testRestartWithTheSameSessionContinuesWithTheStoredPoints() throws {
    let store = temporaryStore()
    var first = makeRecording("Hiking")
    first.receive(fix(latitude: 0, seconds: 1, altitude: 100, verticalAccuracy: 5))
    first.receive(fix(latitude: 0.0001, seconds: 10))
    try store.save(first.buffer)

    let fileURL = try XCTUnwrap(store.fileURL(for: sessionId))
    XCTAssertEqual(fileURL.lastPathComponent, sessionId.lowercased() + ".json")
    let loaded = try XCTUnwrap(store.load(sessionId: sessionId.lowercased()))
    XCTAssertEqual(loaded, first.buffer)

    var second = GpsTrackRecording(
      sessionId: sessionId, activityType: "Hiking", startedAtMs: startMs, paused: false, existing: loaded)
    XCTAssertEqual(second.buffer.offsetsMs, [1_000, 10_000])
    XCTAssertEqual(second.buffer.altitudesDm, [1_000, nil])
    XCTAssertTrue(second.receive(fix(latitude: 0.0002, seconds: 20)))
    XCTAssertEqual(second.buffer.count, 3)

    // Eine andere Einheit übernimmt keine fremden Punkte.
    let other = GpsTrackRecording(
      sessionId: UUID().uuidString, activityType: "Hiking", startedAtMs: startMs, paused: false, existing: loaded)
    XCTAssertEqual(other.buffer.count, 0)

    store.delete(sessionId: sessionId)
    XCTAssertNil(store.load(sessionId: sessionId))
  }

  func testBuffersOlderThan48HoursAreRemoved() throws {
    let store = temporaryStore()
    let old = UUID().uuidString
    let fresh = UUID().uuidString
    for id in [old, fresh] {
      try store.save(
        GpsTrackBuffer(sessionId: id, activityType: "Running", startedAtUtcEpochMilliseconds: startMs, paused: false))
    }
    let now = Date()
    let oldURL = try XCTUnwrap(store.fileURL(for: old))
    try FileManager.default.setAttributes(
      [.modificationDate: now.addingTimeInterval(-49 * 60 * 60)], ofItemAtPath: oldURL.path)

    store.removeExpired(now: now)

    XCTAssertNil(store.load(sessionId: old))
    XCTAssertNotNil(store.load(sessionId: fresh))
  }

  func testOnlyUuidSessionIdsGetABufferFile() {
    XCTAssertNil(GpsTrackStore.fileName(for: "../escape"))
    XCTAssertNil(GpsTrackStore.fileName(for: ""))
    XCTAssertEqual(GpsTrackStore.fileName(for: sessionId), sessionId.lowercased() + ".json")
    XCTAssertTrue(GpsTrackStore.isSameSession(sessionId, sessionId.lowercased()))
    XCTAssertFalse(GpsTrackStore.isSameSession("x", "x"))
  }

  // MARK: - Status und Freigabe

  func testStatusSlicesFromIndexAndShowsTheLatestFixOnlyWhileRecording() {
    var recording = makeRecording()
    recording.receive(fix(latitude: 0, seconds: 1))
    recording.receive(fix(latitude: 0.0001, seconds: 6, altitude: 50, verticalAccuracy: 3))
    recording.receive(fix(latitude: 0.0002, seconds: 11, accuracy: 4, speed: 2.5))

    let active = GpsTrackRecorder.status(
      buffer: recording.buffer,
      fromIndex: 1,
      active: recording,
      recordingSessionId: sessionId,
      authorization: "whenInUse",
      preciseLocation: true
    )
    XCTAssertEqual(active.sessionId, sessionId)
    XCTAssertEqual(active.authorization, "whenInUse")
    XCTAssertTrue(active.preciseLocation)
    XCTAssertFalse(active.paused)
    XCTAssertEqual(active.pointCount, 3)
    XCTAssertEqual(active.fromIndex, 1)
    XCTAssertEqual(active.offsetsMs, [6_000, 11_000])
    XCTAssertEqual(active.latitudesE6, [100, 200])
    XCTAssertEqual(active.longitudesE6, [0, 0])
    XCTAssertEqual(active.altitudesDm, [500, nil])
    XCTAssertEqual(active.horizontalAccuracyMeters, 4)
    XCTAssertEqual(active.speedMetersPerSecond, 2.5)
    XCTAssertEqual(active.latestAtUtcEpochMilliseconds, startMs + 11_000)

    let finished = GpsTrackRecorder.status(
      buffer: recording.buffer,
      fromIndex: 10,
      active: nil,
      recordingSessionId: nil,
      authorization: "denied",
      preciseLocation: false
    )
    XCTAssertNil(finished.sessionId)
    XCTAssertEqual(finished.pointCount, 3)
    XCTAssertEqual(finished.fromIndex, 3)
    XCTAssertEqual(finished.offsetsMs, [])
    XCTAssertNil(finished.horizontalAccuracyMeters)
    XCTAssertNil(finished.speedMetersPerSecond)
    XCTAssertNil(finished.latestAtUtcEpochMilliseconds)

    let missing = GpsTrackRecorder.status(
      buffer: nil,
      fromIndex: -5,
      active: nil,
      recordingSessionId: nil,
      authorization: "notDetermined",
      preciseLocation: false
    )
    XCTAssertEqual(missing.pointCount, 0)
    XCTAssertEqual(missing.fromIndex, 0)
    XCTAssertEqual(missing.altitudesDm, [])
  }

  func testAuthorizationNamesFollowTheContract() {
    XCTAssertEqual(GpsTrackRecorder.authorizationName(.notDetermined, accuracy: .fullAccuracy), "notDetermined")
    XCTAssertEqual(GpsTrackRecorder.authorizationName(.denied, accuracy: .reducedAccuracy), "denied")
    XCTAssertEqual(GpsTrackRecorder.authorizationName(.restricted, accuracy: .fullAccuracy), "restricted")
    XCTAssertEqual(GpsTrackRecorder.authorizationName(.authorizedWhenInUse, accuracy: .fullAccuracy), "whenInUse")
    XCTAssertEqual(GpsTrackRecorder.authorizationName(.authorizedAlways, accuracy: .fullAccuracy), "always")
    XCTAssertEqual(
      GpsTrackRecorder.authorizationName(.authorizedWhenInUse, accuracy: .reducedAccuracy), "reducedAccuracy")
    XCTAssertEqual(GpsTrackRecorder.baseAuthorizationName(.authorizedWhenInUse), "whenInUse")
  }
}

/// Reine Hilfen der Plattformansicht `gainer/track-map` (#823), synthetische Punkte am Nullpunkt.
final class GainerTrackMapTests: XCTestCase {
  func testCreationParamsAreParsed() {
    let config = GainerTrackMapConfig.parse(
      [
        "mode": "detail",
        "latitudesE6": [0, 100, 200],
        "longitudesE6": [0, 0, 0],
        "segmentStarts": [0, 2],
        "colors": [0xFF00_FF00, 0xFFFF_0000, 0xFFFF_0000],
        "markers": [["latitudeE6": 100, "longitudeE6": 0, "label": "1"] as [String: Any]],
        "interactive": false,
      ] as [String: Any])
    XCTAssertEqual(config.mode, .detail)
    XCTAssertEqual(config.latitudesE6, [0, 100, 200])
    XCTAssertEqual(config.longitudesE6, [0, 0, 0])
    XCTAssertEqual(config.segmentStarts, [0, 2])
    XCTAssertEqual(config.colors, [0xFF00_FF00, 0xFFFF_0000, 0xFFFF_0000])
    XCTAssertEqual(config.markers, [GainerTrackMapConfig.Marker(latitudeE6: 100, longitudeE6: 0, label: "1")])
    XCTAssertFalse(config.interactive)
  }

  func testColorsOnlyInDetailAndInvalidPointsGiveAnEmptyTrack() {
    let live = GainerTrackMapConfig.parse(
      ["mode": "live", "latitudesE6": [0], "longitudesE6": [0], "colors": [1]] as [String: Any])
    XCTAssertEqual(live.mode, .live)
    XCTAssertEqual(live.latitudesE6, [0])
    XCTAssertNil(live.colors)
    XCTAssertTrue(live.interactive)

    let wrongColorCount = GainerTrackMapConfig.parse(
      ["mode": "detail", "latitudesE6": [0, 100], "longitudesE6": [0, 0], "colors": [1]] as [String: Any])
    XCTAssertNil(wrongColorCount.colors)

    let outside = GainerTrackMapConfig.parse(
      ["mode": "detail", "latitudesE6": [90_000_001], "longitudesE6": [0]] as [String: Any])
    XCTAssertEqual(outside.latitudesE6, [])
    let mismatched = GainerTrackMapConfig.parse(["latitudesE6": [0, 1], "longitudesE6": [0]] as [String: Any])
    XCTAssertEqual(mismatched.latitudesE6, [])
    XCTAssertEqual(GainerTrackMapConfig.parse(nil), GainerTrackMapConfig())
  }

  func testTypedIntegerListsAreAccepted() {
    let wide: [Int64] = [1, -2, 3_000_000_000]
    let wideData = wide.withUnsafeBufferPointer { Data(buffer: $0) }
    XCTAssertEqual(GainerTrackMapConfig.intList(FlutterStandardTypedData(int64: wideData)), [1, -2, 3_000_000_000])
    let narrow: [Int32] = [7, -8]
    let narrowData = narrow.withUnsafeBufferPointer { Data(buffer: $0) }
    XCTAssertEqual(GainerTrackMapConfig.intList(FlutterStandardTypedData(int32: narrowData)), [7, -8])
    XCTAssertNil(GainerTrackMapConfig.intList("nope"))
  }

  func testSegmentRangesStartAtZeroAndIgnoreOutOfRangeStarts() {
    XCTAssertEqual(GainerTrackMapConfig.segmentRanges(count: 5, starts: [3, 0, 9, -1, 3]), [0..<3, 3..<5])
    XCTAssertEqual(GainerTrackMapConfig.segmentRanges(count: 2, starts: []), [0..<2])
    XCTAssertEqual(GainerTrackMapConfig.segmentRanges(count: 0, starts: [0]), [])
  }

  func testGradientStopsFollowTheDistanceAndCompressRuns() throws {
    let stops = try XCTUnwrap(
      GainerTrackMapConfig.gradientStops(
        latitudesE6: [0, 100, 200, 300, 400], longitudesE6: [0, 0, 0, 0, 0], colors: [1, 1, 1, 2, 2]))
    XCTAssertEqual(stops.colors, [1, 1, 2, 2])
    XCTAssertEqual(stops.locations.count, 4)
    for (actual, expected) in zip(stops.locations, [0, 0.5, 0.75, 1.0]) {
      XCTAssertEqual(actual, expected, accuracy: 1e-9)
    }
    XCTAssertNil(GainerTrackMapConfig.gradientStops(latitudesE6: [0, 0], longitudesE6: [0, 0], colors: [1, 2]))
    XCTAssertNil(GainerTrackMapConfig.gradientStops(latitudesE6: [0], longitudesE6: [0], colors: [1]))
    XCTAssertNil(GainerTrackMapConfig.gradientStops(latitudesE6: [0, 100], longitudesE6: [0, 0], colors: [1]))
  }

  func testArgbColorsKeepTheirChannels() {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    XCTAssertTrue(
      GainerTrackMapConfig.color(argb: 0x80FF_4000).getRed(&red, green: &green, blue: &blue, alpha: &alpha))
    XCTAssertEqual(red, 1, accuracy: 0.001)
    XCTAssertEqual(green, 64.0 / 255, accuracy: 0.001)
    XCTAssertEqual(blue, 0, accuracy: 0.001)
    XCTAssertEqual(alpha, 128.0 / 255, accuracy: 0.001)
  }
}
