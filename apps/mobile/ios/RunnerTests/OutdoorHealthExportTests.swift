import CoreLocation
import HealthKit
import XCTest
@testable import Runner

/// Outdoor-Einheiten in Apple Health (#823): Sportarten, Route und Import. Synthetische Orte am
/// Nullpunkt (0° N, 0° O), keine echten Standortdaten.
final class OutdoorHealthExportTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  // MARK: - Sportarten

  func testOutdoorKindsMapToHikingAndCycling() throws {
    let hiking = try XCTUnwrap(NativeHealthKit.cardioWorkoutKind(for: "Hiking"))
    XCTAssertEqual(hiking.activityType, .hiking)
    XCTAssertFalse(hiking.indoor)
    XCTAssertEqual(hiking.distance, .distanceWalkingRunning)
    let cycling = try XCTUnwrap(NativeHealthKit.cardioWorkoutKind(for: "OutdoorCycling"))
    XCTAssertEqual(cycling.activityType, .cycling)
    XCTAssertFalse(cycling.indoor)
    XCTAssertEqual(cycling.distance, .distanceCycling)
    let indoorCycling = try XCTUnwrap(NativeHealthKit.cardioWorkoutKind(for: "IndoorCycling"))
    XCTAssertTrue(indoorCycling.indoor)
  }

  func testImportNamesHikingAndTellsOutdoorFromIndoorCycling() {
    XCTAssertEqual(NativeHealthActivity.activityKind(.hiking), "hiking")
    XCTAssertEqual(NativeHealthActivity.activityKind(.cycling), "cycling")
    func cycling(_ metadata: [String: Any]?) -> HKWorkout {
      HKWorkout(
        activityType: .cycling,
        start: start,
        end: start.addingTimeInterval(600),
        duration: 600,
        totalEnergyBurned: nil,
        totalDistance: nil,
        metadata: metadata
      )
    }
    XCTAssertFalse(NativeHealthActivity.isIndoor(cycling([HKMetadataKeyIndoorWorkout: false])))
    XCTAssertTrue(NativeHealthActivity.isIndoor(cycling([HKMetadataKeyIndoorWorkout: true])))
    // Ohne Angabe gilt ein Rad-Workout als draußen.
    XCTAssertFalse(NativeHealthActivity.isIndoor(cycling(nil)))
  }

  func testWatchUsesTheOutdoorSportsButStaysIndoorWithoutGps() throws {
    XCTAssertEqual(NativeWatchConnectivity.cardioActivityType("Hiking"), .hiking)
    XCTAssertEqual(NativeWatchConnectivity.cardioActivityType("OutdoorCycling"), .cycling)
    XCTAssertEqual(NativeWatchConnectivity.cardioActivityType("Treadmill"), .running)
    let configuration = try XCTUnwrap(
      NativeWatchConnectivity.workoutConfiguration(kind: "cardio", activityType: "OutdoorCycling"))
    XCTAssertEqual(configuration.activityType, .cycling)
    XCTAssertEqual(configuration.locationType, .indoor)
  }

  // MARK: - Route

  func testRouteLocationsUseStartPlusOffsetAndOptionalAltitude() throws {
    let track = NativeCardioTrack(
      offsetsMs: [0, 1_500, 4_000],
      latitudesE6: [0, 100, -200],
      longitudesE6: [0, 50, 1_000_000],
      altitudesDm: [123, nil, -5]
    )
    let locations = try XCTUnwrap(
      NativeHealthKit.routeLocations(track: track, startedAt: start, completedAt: start.addingTimeInterval(60)))
    XCTAssertEqual(locations.count, 3)
    XCTAssertEqual(locations[0].timestamp, start)
    XCTAssertEqual(locations[1].timestamp, start.addingTimeInterval(1.5))
    XCTAssertEqual(locations[1].coordinate.latitude, 0.0001, accuracy: 1e-12)
    XCTAssertEqual(locations[1].coordinate.longitude, 0.00005, accuracy: 1e-12)
    XCTAssertEqual(locations[2].coordinate.latitude, -0.0002, accuracy: 1e-12)
    XCTAssertEqual(locations[2].coordinate.longitude, 1, accuracy: 1e-12)
    XCTAssertEqual(locations[0].altitude, 12.3, accuracy: 1e-9)
    XCTAssertEqual(locations[0].verticalAccuracy, NativeHealthKit.routeVerticalAccuracyMeters)
    XCTAssertEqual(locations[1].verticalAccuracy, -1)
    XCTAssertEqual(locations[2].altitude, -0.5, accuracy: 1e-9)
    XCTAssertEqual(locations[0].horizontalAccuracy, NativeHealthKit.routeHorizontalAccuracyMeters)

    let flat = try XCTUnwrap(
      NativeHealthKit.routeLocations(
        track: NativeCardioTrack(offsetsMs: [0], latitudesE6: [0], longitudesE6: [0], altitudesDm: nil),
        startedAt: start,
        completedAt: start.addingTimeInterval(60)
      ))
    XCTAssertEqual(flat.first?.verticalAccuracy, -1)
  }

  func testInvalidTracksAreRejectedAndPointsAfterTheEndDropped() throws {
    let end = start.addingTimeInterval(10)
    func locations(
      _ offsets: [Int64], _ latitudes: [Int64], _ longitudes: [Int64], _ altitudes: [Int64?]? = nil
    ) -> [CLLocation]? {
      NativeHealthKit.routeLocations(
        track: NativeCardioTrack(
          offsetsMs: offsets, latitudesE6: latitudes, longitudesE6: longitudes, altitudesDm: altitudes),
        startedAt: start,
        completedAt: end
      )
    }
    // Leer oder Längen passen nicht.
    XCTAssertNil(locations([], [], []))
    XCTAssertNil(locations([0, 1_000], [0], [0, 0]))
    XCTAssertNil(locations([0], [0], [0], []))
    // Versätze negativ oder nicht streng steigend.
    XCTAssertNil(locations([-1], [0], [0]))
    XCTAssertNil(locations([1_000, 1_000], [0, 0], [0, 0]))
    // Koordinaten oder Höhe außerhalb.
    XCTAssertNil(locations([0], [90_000_001], [0]))
    XCTAssertNil(locations([0], [0], [-180_000_001]))
    XCTAssertNil(locations([0], [0], [0], [90_001]))
    XCTAssertNil(locations([0], [0], [0], [-5_001]))
    // Mehr Punkte als erlaubt.
    let many = Array(0...Int64(NativeHealthKit.maxRoutePoints))
    let zeros = [Int64](repeating: 0, count: many.count)
    XCTAssertNil(locations(many, zeros, zeros))

    // Punkte nach dem Ende entfallen; ein Punkt genau am Ende bleibt.
    let cropped = try XCTUnwrap(locations([0, 10_000, 10_001], [0, 100, 200], [0, 0, 0]))
    XCTAssertEqual(cropped.count, 2)
    XCTAssertEqual(cropped.last?.timestamp, end)
  }

  func testRouteCarriesGainersKeysSoReplacingAVersionRemovesIt() {
    let identifier = "gainer.cardio.v1." + String(repeating: "a", count: 64)
    let metadata = NativeHealthKit.routeMetadata(identifier: identifier, version: 3)
    XCTAssertEqual(metadata[NativeHealthKit.cardioSampleIdentifierKey] as? String, identifier)
    XCTAssertEqual((metadata[NativeHealthKit.cardioSampleVersionKey] as? NSNumber)?.int64Value, 3)
    // Nicht HealthKits Sync-Schlüssel, sonst ersetzte HealthKit Route und Workout gegenseitig.
    XCTAssertNil(metadata[HKMetadataKeySyncIdentifier])
    XCTAssertTrue(NativeHealthKit.isStaleCardioSample(metadata: metadata, identifier: identifier, keepVersion: 4))
    XCTAssertTrue(NativeHealthKit.isStaleCardioSample(metadata: metadata, identifier: identifier, keepVersion: nil))
    XCTAssertFalse(NativeHealthKit.isStaleCardioSample(metadata: metadata, identifier: identifier, keepVersion: 3))
    XCTAssertTrue(NativeHealthKit.associatedSampleTypes().contains(HKSeriesType.workoutRoute()))
  }

  func testRouteTypeIsRequestedButNotRequiredForTheExport() {
    XCTAssertTrue(GainerHealthTypes.phoneShare.contains(HKSeriesType.workoutRoute()))
    // Nur schreiben: Gainer liest keine Routen anderer Apps.
    XCTAssertFalse(GainerHealthTypes.phoneRead.contains(HKSeriesType.workoutRoute()))
    XCTAssertFalse(GainerHealthTypes.cardioShare.contains(HKSeriesType.workoutRoute()))
    XCTAssertFalse(GainerHealthTypes.watchShare.contains(HKSeriesType.workoutRoute()))
  }

  // MARK: - Pigeon

  func testExportTrackComesFromThePigeonFields() {
    var export = PlatformCardioExport(
      accountId: "account",
      sessionId: "session",
      syncVersion: 1,
      activityType: "Running",
      startedAtUtcEpochMilliseconds: 1,
      endedAtUtcEpochMilliseconds: 2,
      sampleIntervalSeconds: 5,
      heartRateBpm: []
    )
    XCTAssertNil(GainerMobilePlatform.cardioTrack(export))
    export.trackOffsetsMs = []
    XCTAssertNil(GainerMobilePlatform.cardioTrack(export))
    export.trackOffsetsMs = [0, 1_000]
    export.trackLatitudesE6 = [0, 100]
    export.trackLongitudesE6 = [0, 0]
    export.trackAltitudesDm = [nil, 12]
    XCTAssertEqual(
      GainerMobilePlatform.cardioTrack(export),
      NativeCardioTrack(offsetsMs: [0, 1_000], latitudesE6: [0, 100], longitudesE6: [0, 0], altitudesDm: [nil, 12])
    )
    // Fehlende Breiten ergeben eine ungültige Strecke, die der Export ablehnt.
    export.trackLatitudesE6 = nil
    XCTAssertEqual(GainerMobilePlatform.cardioTrack(export)?.latitudesE6, [])
  }
}
