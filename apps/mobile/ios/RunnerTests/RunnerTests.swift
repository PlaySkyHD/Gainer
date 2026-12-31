import CryptoKit
import Flutter
import HealthKit
import UIKit
import AVFoundation
import XCTest
import UserNotifications
@testable import Runner

class RunnerTests: XCTestCase {

  func testExtensionSnapshotAllowsOnlyKnownNeutralRoutes() throws {
    let snapshot = try XCTUnwrap(
      GainerNeutralExtensionSnapshot(
        schemaVersion: 1,
        generation: 2,
        updatedAtUtcEpochMilliseconds: 1_800_000_000_000,
        availableRoutes: ["training", "checkIn", "training"]
      )
    )
    XCTAssertEqual(snapshot.availableRoutes, ["checkIn", "training"])
    XCTAssertNil(
      GainerNeutralExtensionSnapshot(
        schemaVersion: 1,
        generation: 3,
        updatedAtUtcEpochMilliseconds: 1_800_000_000_000,
        availableRoutes: ["account", "nutrition"]
      )
    )
  }

  func testExtensionRouteParserRejectsUnknownRoutesAndExtraParameters() throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    XCTAssertEqual(
      GainerPendingRoute.parse(
        url: try XCTUnwrap(URL(string: "gainer://route/training?source=widget")),
        source: "shortcut",
        now: now
      )?.source,
      "widget"
    )
    XCTAssertNil(
      GainerPendingRoute.parse(
        url: try XCTUnwrap(URL(string: "gainer://route/account?source=widget")),
        source: "widget",
        now: now
      )
    )
    XCTAssertNil(
      GainerPendingRoute.parse(
        url: try XCTUnwrap(URL(string: "gainer://route/training?source=widget&token=secret")),
        source: "widget",
        now: now
      )
    )
  }

  func testClearRemovesTheTodaySnapshotAndRejectsLatePublishes() throws {
    let suiteName = "TodaySnapshotStoreTests.\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let store = NativeExtensionSnapshotStore(
      defaultsProvider: { _ in defaults },
      reloadTimelines: {}
    )
    func stored() -> GainerTodaySnapshot? {
      GainerTodaySnapshot.decode(defaults.data(forKey: GainerTodaySnapshot.defaultsKey))
    }
    func snapshot(generation: Int, planText: String = "Beine") -> GainerTodaySnapshot {
      GainerTodaySnapshot(
        schemaVersion: 1,
        generation: generation,
        updatedAtUtcEpochMilliseconds: 1_800_000_000_000,
        valuesVisible: true,
        days: [.init(localDate: "2026-10-22", planText: planText)],
        energyEatenKcal: 500
      )
    }

    try store.publish(snapshot(generation: 5))
    XCTAssertThrowsError(try store.publish(snapshot(generation: 4)))
    XCTAssertThrowsError(try store.publish(snapshot(generation: 6, planText: "")))
    XCTAssertEqual(stored()?.generation, 5)

    XCTAssertThrowsError(try store.clear(minimumGeneration: 5))
    try store.clear(minimumGeneration: 6)
    XCTAssertNil(defaults.data(forKey: GainerTodaySnapshot.defaultsKey))
    XCTAssertThrowsError(
      try store.publish(snapshot(generation: 6)),
      "A delayed publish from the logged-out session must be rejected"
    )
    XCTAssertNil(defaults.data(forKey: GainerTodaySnapshot.defaultsKey))

    try store.publish(snapshot(generation: 7))
    XCTAssertEqual(stored()?.generation, 7)

    // Ein Start ohne Konto räumt auf, der Einstieg wartet auf die Anmeldung.
    let route = try XCTUnwrap(
      GainerPendingRoute(
        destination: "training",
        source: "widget",
        createdAtUtcEpochMilliseconds: Int64(Date().timeIntervalSince1970 * 1000) - 1
      )
    )
    try store.recordRoute(route)
    try store.clear(minimumGeneration: 8, keepPendingRoute: true)
    XCTAssertNil(stored())
    XCTAssertEqual(try store.readPendingRoute(), route)
    try store.clear(minimumGeneration: 9)
    XCTAssertNil(try store.readPendingRoute())
  }

  func testExtensionSnapshotStoreRejectsStaleGenerationAndExpiresRoutes() throws {
    let suiteName = "NativeExtensionSnapshotStoreTests.\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }
    var reloadCount = 0
    let store = NativeExtensionSnapshotStore(
      defaultsProvider: { _ in defaults },
      reloadTimelines: { reloadCount += 1 }
    )
    let first = try XCTUnwrap(
      GainerNeutralExtensionSnapshot(
        schemaVersion: 1,
        generation: 5,
        updatedAtUtcEpochMilliseconds: 1_800_000_000_000,
        availableRoutes: ["training"]
      )
    )
    try store.publish(first)
    XCTAssertThrowsError(
      try store.publish(
        XCTUnwrap(
          GainerNeutralExtensionSnapshot(
            schemaVersion: 1,
            generation: 4,
            updatedAtUtcEpochMilliseconds: 1_800_000_000_001,
            availableRoutes: ["checkIn"]
          )
        )
      )
    )
    XCTAssertEqual(reloadCount, 1)

    try store.clear(minimumGeneration: 6)
    XCTAssertEqual(
      defaults.integer(forKey: GainerNeutralExtensionSnapshot.snapshotMinimumGenerationDefaultsKey),
      6
    )
    XCTAssertThrowsError(try store.publish(first), "A delayed publish from the logged-out session must be rejected")
    let nextSession = try XCTUnwrap(
      GainerNeutralExtensionSnapshot(
        schemaVersion: 1,
        generation: 7,
        updatedAtUtcEpochMilliseconds: 1_800_000_000_002,
        availableRoutes: ["checkIn"]
      )
    )
    try store.publish(nextSession)
    XCTAssertEqual(reloadCount, 3)

    let createdAt = Date(timeIntervalSince1970: 1_800_000_000)
    let route = try XCTUnwrap(
      GainerPendingRoute(
        destination: "training",
        source: "widget",
        createdAtUtcEpochMilliseconds: Int64(createdAt.timeIntervalSince1970 * 1000)
      )
    )
    try store.recordRoute(route)
    XCTAssertEqual(try store.readPendingRoute(now: createdAt.addingTimeInterval(60)), route)
    XCTAssertEqual(try store.consumePendingRoute(now: createdAt.addingTimeInterval(60)), route)
    XCTAssertNil(try store.readPendingRoute(now: createdAt.addingTimeInterval(60)))
    try store.recordRoute(route)
    XCTAssertNil(try store.readPendingRoute(now: createdAt.addingTimeInterval(601)))
    try store.clearPendingRoute()
  }

  @MainActor
  func testNewRouteArrivingDuringDispatchIsRetainedAndDispatched() async throws {
    let suiteName = "NativeRouteDispatcherTests.\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let store = NativeExtensionSnapshotStore(defaultsProvider: { _ in defaults })
    let now = Int64(Date().timeIntervalSince1970 * 1000)
    let firstRoute = try XCTUnwrap(
      GainerPendingRoute(
        destination: "training",
        source: "widget",
        createdAtUtcEpochMilliseconds: now - 1
      )
    )
    let replacementRoute = try XCTUnwrap(
      GainerPendingRoute(
        destination: "checkIn",
        source: "shortcut",
        createdAtUtcEpochMilliseconds: now
      )
    )
    try store.recordRoute(firstRoute)
    let flutterApi = BlockingMobileRouteFlutterApi()
    let dispatcher = NativeRouteDispatcher(snapshotStore: store, flutterApi: flutterApi)
    let firstDispatch = Task { await dispatcher.dispatchPendingRoute() }
    await fulfillment(of: [flutterApi.firstDispatchStarted], timeout: 2)

    try store.recordRoute(replacementRoute)
    await dispatcher.dispatchPendingRoute()
    flutterApi.resumeFirstDispatch()
    await firstDispatch.value
    await fulfillment(of: [flutterApi.secondDispatchStarted], timeout: 2)

    XCTAssertEqual(flutterApi.routes.map(\.destination), ["training", "checkIn"])
    XCTAssertNil(try store.readPendingRoute())
  }

  /// Die eine Anfrage der iPhone-App enthält genau die Vereinigung der bisherigen Einzelmengen.
  func testPhoneHealthTypesAreExactlyTheBundledRequest() {
    let read: Set<HKObjectType> = [
      HKObjectType.workoutType(),
      HKQuantityType(.bodyMass),
      HKQuantityType(.bodyFatPercentage),
      HKQuantityType(.leanBodyMass),
      HKQuantityType(.waistCircumference),
      HKQuantityType(.stepCount),
      HKCategoryType(.sleepAnalysis),
      HKQuantityType(.activeEnergyBurned),
      HKQuantityType(.heartRate),
      HKQuantityType(.distanceWalkingRunning),
      HKQuantityType(.distanceCycling),
      HKQuantityType(.heartRateVariabilitySDNN),
      HKQuantityType(.restingHeartRate),
    ]
    let share: Set<HKSampleType> = [
      HKObjectType.workoutType(),
      HKQuantityType(.bodyMass),
      HKQuantityType(.bodyFatPercentage),
      HKQuantityType(.leanBodyMass),
      HKQuantityType(.waistCircumference),
      HKCategoryType(.sleepAnalysis),
      HKQuantityType(.heartRate),
      HKQuantityType(.distanceWalkingRunning),
      HKQuantityType(.distanceCycling),
      HKQuantityType(.activeEnergyBurned),
      HKSeriesType.workoutRoute(),
    ]
    XCTAssertEqual(GainerHealthTypes.phoneRead, read)
    XCTAssertEqual(GainerHealthTypes.phoneShare, share)
  }

  /// Jede Funktion liest ihre Teilmenge aus dem Vertrag; sie liegt immer in der einen Anfrage.
  func testEveryFeatureSubsetIsPartOfThePhoneRequest() {
    XCTAssertTrue(GainerHealthTypes.checkInRead.isSubset(of: GainerHealthTypes.phoneRead))
    XCTAssertTrue(GainerHealthTypes.activityImportRead.isSubset(of: GainerHealthTypes.phoneRead))
    XCTAssertTrue(GainerHealthTypes.phoneRead.contains(GainerHealthTypes.heartRateVariability))
    XCTAssertTrue(GainerHealthTypes.checkInShare.isSubset(of: GainerHealthTypes.phoneShare))
    XCTAssertTrue(GainerHealthTypes.cardioShare.isSubset(of: GainerHealthTypes.phoneShare))
    XCTAssertEqual(GainerHealthTypes.cardioShare.count, 5)
  }

  func testHealthExportIdentifierIsStableOpaqueAndAccountScoped() throws {
    let accountId = "a1111111-1111-4111-8111-111111111111"
    let workoutId = "b2222222-2222-4222-8222-222222222222"
    let first = try XCTUnwrap(
      NativeHealthKit.stableWorkoutSyncIdentifier(accountId: accountId, workoutId: workoutId)
    )
    XCTAssertEqual(
      first,
      NativeHealthKit.stableWorkoutSyncIdentifier(
        accountId: accountId.uppercased(),
        workoutId: workoutId.uppercased()
      )
    )
    XCTAssertNotEqual(
      first,
      NativeHealthKit.stableWorkoutSyncIdentifier(
        accountId: "c3333333-3333-4333-8333-333333333333",
        workoutId: workoutId
      )
    )
    XCTAssertFalse(first.contains(accountId))
    XCTAssertFalse(first.contains(workoutId))
    XCTAssertNil(NativeHealthKit.stableWorkoutSyncIdentifier(accountId: "account", workoutId: workoutId))
  }

  func testWatchSampleOriginCountsOnlyTheGainerWatchAppUnlessAnyWatchIsAsked() {
    func isWatch(_ source: String, model: String?, app: String? = "xyz.gainer", _ scope: NativeWatchSampleScope)
      -> Bool
    {
      NativeHealthKit.isWatchSample(
        sourceBundleIdentifier: source, deviceModel: model, appBundleIdentifier: app, scope: scope)
    }
    // Die Gainer-Watch-App schreibt Puls ihrer Sitzung selbst.
    XCTAssertTrue(isWatch("xyz.gainer.watchkitapp", model: "Watch", .gainerWatchApp))
    XCTAssertTrue(isWatch("xyz.gainer.watchkitapp", model: nil, .anyAppleWatch))
    // Die ganztägige Messung der Uhr zählt nur bei `.anyAppleWatch`.
    XCTAssertFalse(isWatch("com.apple.health.ABC", model: "Watch", .gainerWatchApp))
    XCTAssertTrue(isWatch("com.apple.health.ABC", model: "Watch", .anyAppleWatch))
    // Gainer selbst, fremde Apps und Gurte zählen nie.
    XCTAssertFalse(isWatch("xyz.gainer", model: "iPhone", .anyAppleWatch))
    XCTAssertFalse(isWatch("com.polar.flow", model: "H10", .anyAppleWatch))
    XCTAssertFalse(isWatch("xyz.gainer.watchkitapp", model: nil, app: nil, .gainerWatchApp))
    XCTAssertFalse(isWatch(".watchkitapp", model: nil, app: "", .gainerWatchApp))
  }

  func testOwnEnergyAndDistanceSamplesOnlyWithoutWatchCoverage() async throws {
    let energy = try XCTUnwrap(HKObjectType.quantityType(forIdentifier: .activeEnergyBurned))
    let distance = try XCTUnwrap(HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning))
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let end = start.addingTimeInterval(58 * 60)
    func writes(_ method: String?, _ type: HKQuantityType, _ store: FakeWatchSampleStore) async -> Bool {
      await NativeHealthKit.writesOwnActivitySample(
        method: method, type: type, start: start, end: end, checker: store)
    }

    // Ohne Uhrproben schreibt der Export Energie und Distanz selbst.
    let empty = FakeWatchSampleStore(samplesExist: false)
    let methodsWithOwnSample = ["met", "heartRate", "power", "speed", "manual"]
    for method in methodsWithOwnSample {
      let writesEnergy = await writes(method, energy, empty)
      XCTAssertTrue(writesEnergy, method)
    }
    let writesDistance = await writes("speed", distance, empty)
    XCTAssertTrue(writesDistance)
    // Gefragt wird nach jeder Apple Watch, auch der ganztägigen Messung, im Zeitraum der Einheit.
    XCTAssertEqual(empty.asked.last?.type, distance)
    XCTAssertEqual(empty.asked.last?.scope, .anyAppleWatch)
    XCTAssertEqual(empty.asked.last?.start, start)
    XCTAssertEqual(empty.asked.last?.end, end)

    // Getragene Uhr: keine eigene Probe neben ihren Proben.
    let worn = FakeWatchSampleStore(samplesExist: true)
    let writesEnergyWorn = await writes("met", energy, worn)
    let writesDistanceWorn = await writes("speed", distance, worn)
    XCTAssertFalse(writesEnergyWorn)
    XCTAssertFalse(writesDistanceWorn)

    // Methode `watch`: Die Uhrsitzung hat gemessen; der Store wird nicht gefragt.
    let unasked = FakeWatchSampleStore(samplesExist: false)
    let writesWatch = await writes("watch", energy, unasked)
    XCTAssertFalse(writesWatch)
    XCTAssertTrue(unasked.asked.isEmpty)

    // Ein Lesefehler zählt wie vorhandene Uhrproben.
    let failing = FakeWatchSampleStore(samplesExist: nil)
    let writesOnError = await writes("met", energy, failing)
    XCTAssertFalse(writesOnError)
  }

  func testStrengthWorkoutIsTraditionalStrengthTrainingWithTotalEnergy() {
    XCTAssertEqual(NativeHealthKit.strengthWorkoutActivityType, .traditionalStrengthTraining)
    XCTAssertEqual(NativeHealthKit.totalEnergy(kcal: 200)?.doubleValue(for: .kilocalorie()), 200)
    XCTAssertNil(NativeHealthKit.totalEnergy(kcal: nil))
    XCTAssertNil(NativeHealthKit.totalEnergy(kcal: 0))
  }

  func testStrengthSamplesCarryTheWorkoutIdentifierAndOnlyOtherVersionsAreStale() throws {
    let identifier = try XCTUnwrap(
      NativeHealthKit.stableWorkoutSyncIdentifier(
        accountId: "a1111111-1111-4111-8111-111111111111",
        workoutId: "c3333333-3333-4333-8333-333333333333"
      )
    )
    let metadata = NativeHealthKit.cardioSampleMetadata(identifier: identifier, version: 2)
    XCTAssertTrue(NativeHealthKit.validExportSyncIdentifier(identifier))
    XCTAssertFalse(
      NativeHealthKit.isStaleCardioSample(metadata: metadata, identifier: identifier, keepVersion: 2))
    XCTAssertTrue(
      NativeHealthKit.isStaleCardioSample(metadata: metadata, identifier: identifier, keepVersion: 3))
    XCTAssertTrue(
      NativeHealthKit.isStaleCardioSample(metadata: metadata, identifier: identifier, keepVersion: nil))
  }

  func testCardioSamplesCarryGainersOwnKeyAndOnlyOtherVersionsAreStale() throws {
    let identifier = try XCTUnwrap(
      NativeHealthKit.stableCardioSyncIdentifier(
        accountId: "a1111111-1111-4111-8111-111111111111",
        sessionId: "b2222222-2222-4222-8222-222222222222"
      )
    )
    let metadata = NativeHealthKit.cardioSampleMetadata(identifier: identifier, version: 3)
    XCTAssertEqual(metadata[NativeHealthKit.cardioSampleIdentifierKey] as? String, identifier)
    XCTAssertEqual((metadata[NativeHealthKit.cardioSampleVersionKey] as? NSNumber)?.int64Value, 3)
    // Proben dürfen keine Sync-Kennung tragen, sonst ersetzt HealthKit sie gegenseitig.
    XCTAssertNil(metadata[HKMetadataKeySyncIdentifier])
    XCTAssertNil(metadata[HKMetadataKeySyncVersion])

    func stale(_ version: Int64, keep: Int64?) -> Bool {
      NativeHealthKit.isStaleCardioSample(
        metadata: NativeHealthKit.cardioSampleMetadata(identifier: identifier, version: version),
        identifier: identifier,
        keepVersion: keep
      )
    }
    XCTAssertFalse(stale(3, keep: 3))
    XCTAssertTrue(stale(2, keep: 3), "ersetztes Workout")
    XCTAssertTrue(stale(4, keep: 3), "abgebrochener Versuch")
    XCTAssertTrue(stale(3, keep: nil), "kein gültiges Workout")
    XCTAssertFalse(
      NativeHealthKit.isStaleCardioSample(
        metadata: NativeHealthKit.cardioSampleMetadata(identifier: "gainer.cardio.v1.other", version: 1),
        identifier: identifier,
        keepVersion: 3
      ),
      "fremde Kennung bleibt"
    )
    XCTAssertFalse(NativeHealthKit.isStaleCardioSample(metadata: nil, identifier: identifier, keepVersion: 3))
    XCTAssertTrue(
      NativeHealthKit.isStaleCardioSample(
        metadata: [NativeHealthKit.cardioSampleIdentifierKey: identifier],
        identifier: identifier,
        keepVersion: 3
      ),
      "ohne Version verwaist"
    )

    // Dieselbe Kennung leitet Dart für das Ledger ab (cardio_repository_test.dart).
    XCTAssertEqual(
      identifier,
      "gainer.cardio.v1.6098a79ba0ef6bfc2bfbb31ecabfdeadf0e0bf06f8a5615ab7ed6bdf8d69c2ab"
    )

    XCTAssertTrue(NativeHealthKit.isUntaggedCardioSample(metadata: nil))
    XCTAssertTrue(NativeHealthKit.isUntaggedCardioSample(metadata: [HKMetadataKeySyncVersion: NSNumber(value: 1)]))
    XCTAssertFalse(NativeHealthKit.isUntaggedCardioSample(metadata: metadata))
  }

  func testOnlyGainerExportIdentifiersCanBeDeleted() throws {
    let accountId = "a1111111-1111-4111-8111-111111111111"
    let unitId = "b2222222-2222-4222-8222-222222222222"
    let workout = try XCTUnwrap(
      NativeHealthKit.stableWorkoutSyncIdentifier(accountId: accountId, workoutId: unitId)
    )
    let cardio = try XCTUnwrap(
      NativeHealthKit.stableCardioSyncIdentifier(accountId: accountId, sessionId: unitId)
    )
    XCTAssertTrue(NativeHealthKit.validExportSyncIdentifier(workout))
    XCTAssertTrue(NativeHealthKit.validExportSyncIdentifier(cardio))
    XCTAssertFalse(NativeHealthKit.validExportSyncIdentifier(workout.uppercased()))
    XCTAssertFalse(NativeHealthKit.validExportSyncIdentifier(String(workout.dropLast())))
    XCTAssertFalse(NativeHealthKit.validExportSyncIdentifier(workout + "0"))
    XCTAssertFalse(NativeHealthKit.validExportSyncIdentifier("gainer-checkin-a1-2026-10-18-weight"))
    XCTAssertFalse(NativeHealthKit.validExportSyncIdentifier("gainer.cardio.v1."))
  }

  func testHealthExportRequiresACompletedBoundedInterval() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    XCTAssertTrue(
      NativeHealthKit.validWorkoutInterval(
        startedAt: now.addingTimeInterval(-3600),
        completedAt: now,
        now: now
      )
    )
    XCTAssertFalse(
      NativeHealthKit.validWorkoutInterval(
        startedAt: now.addingTimeInterval(60),
        completedAt: now,
        now: now
      )
    )
    XCTAssertFalse(
      NativeHealthKit.validWorkoutInterval(
        startedAt: now.addingTimeInterval(-25 * 3600),
        completedAt: now,
        now: now
      )
    )
  }

  func testSleepAnalysisCountsOnlyAsleepPhasesAndUsesEarliestStartAndLatestEnd() throws {
    let night = Date(timeIntervalSince1970: 1_800_000_000)
    func segment(_ value: HKCategoryValueSleepAnalysis, _ from: TimeInterval, _ to: TimeInterval)
      -> NativeSleepSegment
    {
      NativeSleepSegment(
        start: night.addingTimeInterval(from * 60),
        end: night.addingTimeInterval(to * 60),
        rawValue: value.rawValue,
        sourceName: "Watch",
        fromGainer: false
      )
    }
    let window = try XCTUnwrap(
      NativeSleepAnalysis.summarize([
        segment(.inBed, -30, 480),
        segment(.asleepCore, 0, 120),
        segment(.asleepDeep, 120, 180),
        segment(.awake, 180, 195),
        segment(.asleepREM, 195, 255),
        segment(.asleepUnspecified, 255, 300),
      ])
    )
    XCTAssertEqual(window.bedtimeUtcEpochMilliseconds, Int64(night.timeIntervalSince1970 * 1000))
    XCTAssertEqual(
      window.wakeUtcEpochMilliseconds,
      Int64(night.addingTimeInterval(300 * 60).timeIntervalSince1970 * 1000)
    )
    XCTAssertEqual(window.asleepMinutes, 285)
    XCTAssertFalse(window.fromGainer)
    XCTAssertNil(NativeSleepAnalysis.summarize([segment(.inBed, 0, 480), segment(.awake, 0, 30)]))
  }

  func testATypeNotYetAskedForCountsAsNoSamples() {
    XCTAssertTrue(NativeHealthActivity.meansNoSamples(HKError(.errorAuthorizationNotDetermined)))
    XCTAssertTrue(NativeHealthActivity.meansNoSamples(HKError(.errorNoData)))
    XCTAssertFalse(NativeHealthActivity.meansNoSamples(HKError(.errorDatabaseInaccessible)))
  }

  func testRecoveryNightsBelongToTheDayAfterTheEvening() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
      try XCTUnwrap(
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)))
    }
    func segment(_ start: Date, _ end: Date, gainer: Bool = false) -> NativeSleepSegment {
      NativeSleepSegment(
        start: start,
        end: end,
        rawValue: HKCategoryValueSleepAnalysis.asleepCore.rawValue,
        sourceName: "Uhr",
        fromGainer: gainer
      )
    }
    let nights = NativeHealthActivity.nights(
      [
        segment(try date(27, 23, 10), try date(28, 6, 45)),
        // Mittagsschlaf nach 14:00 und vor 18:00 gehört zu keiner Nacht.
        segment(try date(28, 15), try date(28, 16)),
        segment(try date(28, 23), try date(29, 7), gainer: true),
      ],
      from: try date(28, 0), to: try date(30, 0), calendar: calendar)

    XCTAssertEqual(nights.map(\.localDate), ["2026-11-28", "2026-11-29"])
    XCTAssertEqual(nights.map(\.fromGainer), [false, true])
    XCTAssertEqual(
      nights.first?.bedtimeUtcEpochMilliseconds, NativeHealthActivity.milliseconds(try date(27, 23, 10)))
    XCTAssertEqual(
      nights.first?.wakeUtcEpochMilliseconds, NativeHealthActivity.milliseconds(try date(28, 6, 45)))
  }

  func testSleepAnalysisCountsOverlappingSourcesOnceAndPrefersForeignSamples() throws {
    let night = Date(timeIntervalSince1970: 1_800_000_000)
    func segment(_ from: TimeInterval, _ to: TimeInterval, gainer: Bool) -> NativeSleepSegment {
      NativeSleepSegment(
        start: night.addingTimeInterval(from * 60),
        end: night.addingTimeInterval(to * 60),
        rawValue: HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
        sourceName: gainer ? "Gainer" : "iPhone",
        fromGainer: gainer
      )
    }
    let mixed = try XCTUnwrap(
      NativeSleepAnalysis.summarize([
        segment(0, 120, gainer: false),
        segment(60, 180, gainer: false),
        segment(-60, 600, gainer: true),
      ])
    )
    XCTAssertEqual(mixed.asleepMinutes, 180)
    XCTAssertEqual(mixed.sourceName, "iPhone")
    XCTAssertFalse(mixed.fromGainer)

    let own = try XCTUnwrap(NativeSleepAnalysis.summarize([segment(0, 450, gainer: true)]))
    XCTAssertEqual(own.asleepMinutes, 450)
    XCTAssertTrue(own.fromGainer)
  }

  func testCheckInSyncIdentifierMustBeGainerScoped() {
    XCTAssertTrue(NativeHealthKit.validCheckInSyncIdentifier("gainer-checkin-a1-2026-10-18-weight"))
    XCTAssertFalse(NativeHealthKit.validCheckInSyncIdentifier("other-2026-10-18"))
  }

  func testWaistSampleCarriesCentimetersAndSyncIdentifier() {
    let identifier = "gainer-checkin-a1-2026-12-12-waist"
    let sample = NativeHealthKit.quantitySample(
      type: HKQuantityType(.waistCircumference),
      quantity: NativeHealthKit.waistQuantity(centimeters: 82.5),
      measuredAt: Date(timeIntervalSince1970: 1_797_000_000),
      syncIdentifier: identifier,
      version: 7
    )
    XCTAssertEqual(sample.quantity.doubleValue(for: .meter()), 0.825, accuracy: 0.000001)
    XCTAssertEqual(sample.metadata?[HKMetadataKeySyncIdentifier] as? String, identifier)
    XCTAssertEqual((sample.metadata?[HKMetadataKeySyncVersion] as? NSNumber)?.int64Value, 7)
  }

  func testDeleteWaistRejectsForeignIdentifiers() async {
    do {
      _ = try await NativeHealthKit().deleteWaist(syncIdentifier: "other-2026-12-12-waist")
      XCTFail("Eine fremde Kennung darf nichts löschen.")
    } catch {
      XCTAssertEqual(error as? NativeHealthKitError, .invalidSample)
    }
  }

  func testFreshInstallClearsCheckpointsRetainedByTheKeychain() throws {
    let keychain = FakeSessionKeychainStore()
    keychain.values["com.gainer.mobile.secure-session.v1|checkpoint.old"] = Data([1, 2, 3])
    let marker = FakeInstallMarkerStore()
    let session = SecureSessionKeychain(store: keychain, installMarkerStore: marker)

    XCTAssertNil(try session.readCheckpoint(apiOrigin: "https://api.example.test"))
    XCTAssertEqual(
      Set(keychain.deletedServices),
      Set([
        "com.gainer.mobile.secure-session.v1",
        "com.gainer.mobile.pending-handover.v1",
        "com.gainer.mobile.pending-removals.v1",
      ])
    )
    XCTAssertTrue(marker.hasSeenCurrentInstall)
  }

  func testCheckpointIsBoundToCanonicalAPIOriginAndDeviceOnlyAccessibility() throws {
    let keychain = FakeSessionKeychainStore()
    let marker = FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    let session = SecureSessionKeychain(store: keychain, installMarkerStore: marker)
    let checkpoint = Data([0, 1, 127, 128, 255])

    try session.writeCheckpoint(checkpoint, apiOrigin: "https://api.example.test")

    XCTAssertEqual(
      try session.readCheckpoint(apiOrigin: "https://API.EXAMPLE.TEST:443"),
      checkpoint
    )
    try session.writeCheckpoint(Data([7]), apiOrigin: "https://[2001:db8::1]")
    XCTAssertEqual(
      try session.readCheckpoint(apiOrigin: "https://[2001:db8::1]:443"),
      Data([7])
    )
    XCTAssertNil(try session.readCheckpoint(apiOrigin: "https://other.example.test"))
    XCTAssertEqual(keychain.lastAccessibility, .whenUnlockedThisDeviceOnly)
    XCTAssertEqual(keychain.lastAccount?.hasPrefix("checkpoint."), true)

    try session.writeCheckpoint(Data([9]), apiOrigin: "http://[::1]:8080")
    XCTAssertEqual(try session.readCheckpoint(apiOrigin: "http://[::1]:8080"), Data([9]))
  }

  func testCheckpointRejectsInsecureOrNonOriginURLs() {
    let session = SecureSessionKeychain(
      store: FakeSessionKeychainStore(),
      installMarkerStore: FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    )

    XCTAssertThrowsError(try session.readCheckpoint(apiOrigin: "http://api.example.test"))
    XCTAssertThrowsError(try session.readCheckpoint(apiOrigin: "http://[2001:db8::1]"))
    XCTAssertThrowsError(try session.readCheckpoint(apiOrigin: "https://api.example.test/path"))
    XCTAssertThrowsError(try session.readCheckpoint(apiOrigin: "https://user:pass@example.test"))
  }

  func testClearRemovesOnlyTheSelectedOriginCheckpoint() throws {
    let keychain = FakeSessionKeychainStore()
    let session = SecureSessionKeychain(
      store: keychain,
      installMarkerStore: FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    )
    try session.writeCheckpoint(Data([1]), apiOrigin: "https://one.example.test")
    try session.writeCheckpoint(Data([2]), apiOrigin: "https://two.example.test")

    try session.clearCheckpoint(apiOrigin: "https://one.example.test")

    XCTAssertNil(try session.readCheckpoint(apiOrigin: "https://one.example.test"))
    XCTAssertEqual(try session.readCheckpoint(apiOrigin: "https://two.example.test"), Data([2]))
  }

  func testWriteFailureKeepsThePreviouslyStoredCheckpoint() throws {
    let keychain = FakeSessionKeychainStore()
    let session = SecureSessionKeychain(
      store: keychain,
      installMarkerStore: FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    )
    try session.writeCheckpoint(Data([1, 2]), apiOrigin: "https://api.example.test")
    keychain.writeError = TestFailure.writeRejected

    XCTAssertThrowsError(
      try session.writeCheckpoint(Data([3, 4]), apiOrigin: "https://api.example.test")
    )
    XCTAssertEqual(
      try session.readCheckpoint(apiOrigin: "https://api.example.test"),
      Data([1, 2])
    )
  }

  func testPendingHandoverIsSeparateAndBoundToOriginAndAccount() throws {
    let accountA = "a1111111-1111-4111-8111-111111111111"
    let accountB = "b2222222-2222-4222-8222-222222222222"
    let keychain = FakeSessionKeychainStore()
    let session = SecureSessionKeychain(
      store: keychain,
      installMarkerStore: FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    )
    let record = Data("opaque pending handover".utf8)
    try session.writeCheckpoint(Data([7, 8, 9]), apiOrigin: "https://api.example.test")

    try session.writePendingHandover(
      record,
      apiOrigin: "https://api.example.test",
      accountId: accountA
    )

    XCTAssertEqual(
      try session.readPendingHandover(apiOrigin: "https://api.example.test", accountId: accountA.uppercased()),
      record
    )
    XCTAssertNil(try session.readPendingHandover(apiOrigin: "https://api.example.test", accountId: accountB))
    XCTAssertNil(try session.readPendingHandover(apiOrigin: "https://other.example.test", accountId: accountA))
    XCTAssertEqual(keychain.lastService, "com.gainer.mobile.pending-handover.v1")
    XCTAssertEqual(keychain.lastAccessibility, .whenUnlockedThisDeviceOnly)
    XCTAssertEqual(try session.readCheckpoint(apiOrigin: "https://api.example.test"), Data([7, 8, 9]))

    try session.clearPendingHandover(apiOrigin: "https://api.example.test", accountId: accountA)
    XCTAssertNil(try session.readPendingHandover(apiOrigin: "https://api.example.test", accountId: accountA))
  }

  func testPendingHandoverRejectsEmptyOrOversizedRecordsAndBlankAccountIds() {
    let session = SecureSessionKeychain(
      store: FakeSessionKeychainStore(),
      installMarkerStore: FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    )

    XCTAssertThrowsError(try session.writePendingHandover(Data(), apiOrigin: "https://api.example.test", accountId: "a1111111-1111-4111-8111-111111111111"))
    XCTAssertThrowsError(try session.writePendingHandover(Data(repeating: 0, count: 64 * 1024 + 1), apiOrigin: "https://api.example.test", accountId: "a1111111-1111-4111-8111-111111111111"))
    XCTAssertThrowsError(try session.readPendingHandover(apiOrigin: "https://api.example.test", accountId: "  "))
    XCTAssertThrowsError(try session.readPendingHandover(apiOrigin: "https://api.example.test", accountId: "account-a"))
  }

  func testPendingRemovalsAreSeparateFromTheCheckpointAndRemovedOneByOne() throws {
    let accountA = "a1111111-1111-4111-8111-111111111111"
    let accountB = "b2222222-2222-4222-8222-222222222222"
    let keychain = FakeSessionKeychainStore()
    let session = SecureSessionKeychain(
      store: keychain,
      installMarkerStore: FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    )
    try session.writeCheckpoint(Data([7, 8, 9]), apiOrigin: "https://api.example.test")
    XCTAssertEqual(try session.readPendingRemovals(), [])

    try session.addPendingRemoval(accountId: accountA.uppercased())
    try session.addPendingRemoval(accountId: accountA)
    try session.addPendingRemoval(accountId: accountB)
    XCTAssertEqual(keychain.lastService, "com.gainer.mobile.pending-removals.v1")
    XCTAssertEqual(keychain.lastAccessibility, .whenUnlockedThisDeviceOnly)
    XCTAssertEqual(try session.readPendingRemovals(), [accountA, accountB])

    try session.clearCheckpoint(apiOrigin: "https://api.example.test")
    XCTAssertEqual(try session.readPendingRemovals(), [accountA, accountB])

    try session.removePendingRemoval(accountId: accountA)
    XCTAssertEqual(try session.readPendingRemovals(), [accountB])
    try session.removePendingRemoval(accountId: accountB)
    XCTAssertEqual(try session.readPendingRemovals(), [])
    XCTAssertTrue(keychain.values.isEmpty)

    XCTAssertThrowsError(try session.addPendingRemoval(accountId: "account-a"))
    XCTAssertThrowsError(try session.removePendingRemoval(accountId: "  "))
  }

  func testFreshInstallDiscardsPendingRemovals() throws {
    let keychain = FakeSessionKeychainStore()
    let before = SecureSessionKeychain(
      store: keychain,
      installMarkerStore: FakeInstallMarkerStore(hasSeenCurrentInstall: true)
    )
    try before.addPendingRemoval(accountId: "a1111111-1111-4111-8111-111111111111")

    let reinstalled = SecureSessionKeychain(
      store: keychain,
      installMarkerStore: FakeInstallMarkerStore()
    )
    XCTAssertEqual(try reinstalled.readPendingRemovals(), [])
  }

  @MainActor
  func testTimerNotificationReplacesOlderGenerationAndCancelRemovesIt() async throws {
    let suiteName = "NativeTimerNotificationsTests.\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let center = FakeLocalNotificationCenter()
    let notifications = NativeTimerNotifications(notificationCenter: center, defaults: defaults)
    let target = Int64(Date().addingTimeInterval(120).timeIntervalSince1970 * 1000)

    try await notifications.schedule(workoutId: "workout-a", generation: 4, targetAtUtcEpochMilliseconds: target)
    try await notifications.schedule(workoutId: "workout-a", generation: 5, targetAtUtcEpochMilliseconds: target + 60_000)
    try await notifications.schedule(workoutId: "workout-a", generation: 3, targetAtUtcEpochMilliseconds: target + 30_000)

    XCTAssertEqual(center.pending.count, 1)
    XCTAssertTrue(center.pending.keys.first?.hasSuffix(".5") == true)
    XCTAssertEqual(defaults.object(forKey: "com.gainer.mobile.pause.generation.\(notificationKey(for: "workout-a"))") as? Int64, 5)

    await notifications.cancel(workoutId: "workout-a")
    XCTAssertTrue(center.pending.isEmpty)
    XCTAssertTrue(center.removedDelivered.contains { $0.hasPrefix("com.gainer.mobile.pause.") })
    try await notifications.schedule(workoutId: "workout-a", generation: 5, targetAtUtcEpochMilliseconds: target + 90_000)
    XCTAssertTrue(center.pending.isEmpty, "A late schedule from the canceled timer generation must stay canceled.")
  }

  @MainActor
  func testCardioTargetNotificationIsReplacedAndRemoved() async throws {
    let center = FakeLocalNotificationCenter()
    let alerts = NativeCardioAlerts(notificationCenter: center)
    let message = CardioAlertMessage.targetReached(targetSeconds: 300, title: "Crosstrainer")

    await alerts.scheduleTarget(message, at: Date().addingTimeInterval(120), soundId: "digital_alarm")
    await alerts.scheduleTarget(message, at: Date().addingTimeInterval(600), soundId: "digital_alarm")
    XCTAssertEqual(center.pending.count, 1)
    let request = try XCTUnwrap(center.pending["com.gainer.mobile.cardio.target"])
    let trigger = try XCTUnwrap(request.trigger as? UNTimeIntervalNotificationTrigger)
    XCTAssertEqual(trigger.timeInterval, 600, accuracy: 5)
    XCTAssertNotNil(request.content.sound)

    // Pause oder Ende: keine geplante Meldung mehr.
    await alerts.scheduleTarget(message, at: nil, soundId: "digital_alarm")
    XCTAssertTrue(center.pending.isEmpty)
  }

  func testTimerNotificationShowsBannerWithoutSoundWhileAppIsOpen() {
    // Die geöffnete App spielt den gewählten Ton selbst; ein zweiter Ton entfällt.
    XCTAssertEqual(
      TimerNotificationDelegate.presentationOptions(forIdentifier: "com.gainer.mobile.pause.\(notificationKey(for: "workout-a")).4"),
      [.banner, .list]
    )
    XCTAssertNil(TimerNotificationDelegate.presentationOptions(forIdentifier: "com.gainer.mobile.other.4"))
    XCTAssertNil(TimerNotificationDelegate.presentationOptions(forIdentifier: "reminder.weekly"))
  }

  func testReminderShowsBannerWithoutSoundAndOpensItsDestination() {
    let identifier = "com.gainer.mobile.reminder.week-review.2026-10-26"
    XCTAssertEqual(TimerNotificationDelegate.presentationOptions(forIdentifier: identifier), [.banner, .list])

    let now = Date(timeIntervalSince1970: 1_800_000_000)
    for destination in ["training", "checkIn", "overview", "yearReview"] {
      let route = NativeReminders.route(forIdentifier: identifier, userInfo: ["destination": destination], now: now)
      XCTAssertEqual(route?.destination, destination)
      XCTAssertEqual(route?.source, "notification")
      XCTAssertEqual(route?.createdAtUtcEpochMilliseconds, 1_800_000_000_000)
    }
    XCTAssertNil(NativeReminders.route(forIdentifier: identifier, userInfo: ["destination": "account"]))
    XCTAssertNil(NativeReminders.route(forIdentifier: identifier, userInfo: [:]))
    XCTAssertNil(NativeReminders.route(forIdentifier: "com.gainer.mobile.pause.x.1", userInfo: ["destination": "training"]))
  }

  func testReminderPermissionMapsSystemStatus() {
    XCTAssertEqual(NativeReminders.permission(for: .notDetermined), .notDetermined)
    XCTAssertEqual(NativeReminders.permission(for: .denied), .denied)
    XCTAssertEqual(NativeReminders.permission(for: .authorized), .authorized)
    XCTAssertEqual(NativeReminders.permission(for: .provisional), .authorized)
  }

  @MainActor
  func testRemindersReplaceOnlyOwnEntriesAndUseLocalTime() async throws {
    let center = FakeLocalNotificationCenter()
    let reminders = NativeReminders(
      notificationCenter: center,
      calendar: { Calendar(identifier: .gregorian) }
    )
    let foreign = "com.gainer.mobile.pause.a.1"
    try await center.add(UNNotificationRequest(identifier: foreign, content: UNNotificationContent(), trigger: nil))
    let session = reminders.beginSession()

    let plan = [reminder("training.2026-10-24"), reminder("training.2026-10-26")]
    try await reminders.replaceAll(generation: session, reminders: plan, keepDelivered: [])
    try await reminders.replaceAll(generation: session, reminders: plan, keepDelivered: [])
    XCTAssertEqual(center.pending.count, 3)

    let request = try XCTUnwrap(center.pending["com.gainer.mobile.reminder.training.2026-10-24"])
    XCTAssertEqual(request.content.title, "Heute steht Beine an")
    XCTAssertEqual(request.content.sound, .default)
    XCTAssertEqual(request.content.userInfo["destination"] as? String, "training")
    let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
    XCTAssertFalse(trigger.repeats)
    XCTAssertNil(trigger.dateComponents.timeZone)
    XCTAssertEqual(trigger.dateComponents.year, 2026)
    XCTAssertEqual(trigger.dateComponents.month, 10)
    XCTAssertEqual(trigger.dateComponents.day, 24)
    XCTAssertEqual(trigger.dateComponents.hour, 17)
    XCTAssertEqual(trigger.dateComponents.minute, 5)

    center.deliveredIdentifiers = [
      foreign,
      "com.gainer.mobile.reminder.training.2026-10-23",
      "com.gainer.mobile.reminder.training.2026-10-24",
    ]
    try await reminders.replaceAll(
      generation: session,
      reminders: [reminder("training.2026-10-26")],
      keepDelivered: ["training.2026-10-24"]
    )
    XCTAssertEqual(Set(center.pending.keys), [foreign, "com.gainer.mobile.reminder.training.2026-10-26"])
    XCTAssertEqual(center.removedDelivered, ["com.gainer.mobile.reminder.training.2026-10-23"])
  }

  @MainActor
  func testRemindersOfEndedSessionStayRemovedAndNeverTouchTheNextSession() async throws {
    let center = FakeLocalNotificationCenter()
    let reminders = NativeReminders(notificationCenter: center)
    let first = reminders.beginSession()
    try await reminders.replaceAll(generation: first, reminders: [reminder("training.2026-10-24")], keepDelivered: [])
    center.deliveredIdentifiers = ["com.gainer.mobile.reminder.training.2026-10-23"]

    try await reminders.clearAll(generation: first)
    XCTAssertTrue(center.pending.isEmpty)
    XCTAssertEqual(center.removedDelivered, ["com.gainer.mobile.reminder.training.2026-10-23"])
    try await reminders.replaceAll(generation: first, reminders: [reminder("training.2026-10-24")], keepDelivered: [])
    XCTAssertTrue(center.pending.isEmpty, "A late plan of the ended session must stay without effect.")

    let second = reminders.beginSession()
    try await reminders.replaceAll(generation: second, reminders: [reminder("training.2026-10-24")], keepDelivered: [])
    try await reminders.replaceAll(generation: first, reminders: [], keepDelivered: [])
    try await reminders.clearAll(generation: first)
    XCTAssertEqual(center.pending.count, 1)
  }

  @MainActor
  func testRemindersClearDuringPlanningLeavesNothingBehind() async throws {
    let center = FakeLocalNotificationCenter()
    let reminders = NativeReminders(notificationCenter: center)
    let session = reminders.beginSession()
    let plan = (10...28).map { reminder("training.2026-10-\($0)") }
    let planning = Task { try await reminders.replaceAll(generation: session, reminders: plan, keepDelivered: []) }
    await Task.yield()
    try await reminders.clearAll(generation: session)
    try await planning.value
    XCTAssertTrue(center.pending.isEmpty)
  }

  func testReminderDateFollowsTheDeviceCalendar() {
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = TimeZone(identifier: "Europe/Berlin")!
    let components = NativeReminders.dateComponents(for: reminder("training.2026-10-24"), calendar: buddhist)
    XCTAssertEqual(components.year, 2569)
    XCTAssertEqual(components.month, 10)
    XCTAssertEqual(components.day, 24)
    XCTAssertEqual(components.hour, 17)
    XCTAssertEqual(components.minute, 5)
    XCTAssertNil(components.timeZone)
  }

  /// Erinnerung um 17:05 am Tag aus der Id.
  private func reminder(_ id: String) -> PlatformReminder {
    let day = id.suffix(10).split(separator: "-").compactMap { Int64($0) }
    return PlatformReminder(
      id: id,
      destination: "training",
      title: "Heute steht Beine an",
      body: "Tippe, um dein Training zu öffnen.",
      year: day[0],
      month: day[1],
      day: day[2],
      hour: 17,
      minute: 5
    )
  }

  @MainActor
  func testTimerNotificationAcceptsSoundIdAndKeepsSystemSoundWithoutBundledFile() async throws {
    let suiteName = "NativeTimerNotificationsTests.\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let center = FakeLocalNotificationCenter()
    let notifications = NativeTimerNotifications(notificationCenter: center, defaults: defaults)
    let target = Int64(Date().addingTimeInterval(120).timeIntervalSince1970 * 1000)

    try await notifications.schedule(workoutId: "workout-a", generation: 1, targetAtUtcEpochMilliseconds: target, soundId: "gong")

    let request = try XCTUnwrap(center.pending.values.first)
    XCTAssertNotNil(request.content.sound)
  }

  @MainActor
  func testTimerSoundSessionIsAudibleInSilentModeAndDucksOtherAudio() throws {
    let fake = FakeTimerAudioSession()
    let session = TimerSoundSession(session: fake)

    _ = try session.activate()

    XCTAssertEqual(TimerSoundSession.category, .playback, "Only .playback is audible with the ring/silent switch on silent.")
    XCTAssertTrue(TimerSoundSession.options.contains(.mixWithOthers), "Music from other apps must keep playing.")
    XCTAssertTrue(TimerSoundSession.options.contains(.duckOthers))
    XCTAssertEqual(fake.categories.count, 1)
    XCTAssertEqual(fake.categories.first?.category, AVAudioSession.Category.playback)
    XCTAssertEqual(fake.categories.first?.mode, AVAudioSession.Mode.default)
    XCTAssertEqual(fake.categories.first?.options, AVAudioSession.CategoryOptions([.mixWithOthers, .duckOthers]))
    XCTAssertEqual(fake.activations.map(\.active), [true])
  }

  @MainActor
  func testTimerSoundSessionIsReleasedAfterTheLatestSoundOnly() throws {
    let fake = FakeTimerAudioSession()
    let session = TimerSoundSession(session: fake)

    let first = try session.activate()
    let second = try session.activate()
    session.release(first)
    XCTAssertEqual(fake.activations.map(\.active), [true, true], "A replaced sound must not release the session of the next one.")

    session.release(second)
    session.release(second)
    XCTAssertEqual(fake.activations.map(\.active), [true, true, false])
    XCTAssertEqual(fake.activations.last?.options, AVAudioSession.SetActiveOptions.notifyOthersOnDeactivation)
  }

  @MainActor
  func testTimerSoundSessionStaysInactiveWhenActivationFails() {
    let fake = FakeTimerAudioSession()
    fake.failActivation = true
    let session = TimerSoundSession(session: fake)

    XCTAssertThrowsError(try session.activate())
    session.release(1)

    XCTAssertEqual(fake.activations.map(\.active), [true])
  }

  @MainActor
  func testYearReviewSoundFollowsSilentSwitchAndMixesWithOtherAudio() throws {
    let fake = FakeTimerAudioSession()
    let sounds = NativeYearReviewSounds(session: fake, isSessionInUse: { false })

    for soundId in NativeYearReviewSounds.knownSoundIds { try sounds.play(soundId: soundId) }
    sounds.stop()

    XCTAssertEqual(fake.categories.count, NativeYearReviewSounds.knownSoundIds.count)
    XCTAssertTrue(fake.categories.allSatisfy { $0.category == .ambient && $0.options == [] })
    XCTAssertTrue(fake.activations.isEmpty, "Other audio must not be interrupted or ducked.")
  }

  @MainActor
  func testYearReviewSoundLeavesTheSessionToTimerSoundsAndAnnouncements() throws {
    let fake = FakeTimerAudioSession()
    let sounds = NativeYearReviewSounds(session: fake, isSessionInUse: { true })

    try sounds.play(soundId: "step")

    XCTAssertTrue(fake.categories.isEmpty)
  }

  @MainActor
  func testTimerSoundCountsAsPlayingUntilTheSystemSoundEnds() async throws {
    var end: (@Sendable () -> Void)?
    let sounds = NativeTimerSounds(
      session: TimerSoundSession(session: FakeTimerAudioSession()),
      playSystemSound: { _, completion in end = completion }
    )
    XCTAssertFalse(sounds.isPlaying)

    try sounds.play(soundId: NativeTimerSounds.systemSoundId)
    XCTAssertTrue(sounds.isPlaying, "The system sound does not use the app's audio session.")

    try XCTUnwrap(end)()
    for _ in 0..<100 where sounds.isPlaying { try await Task.sleep(nanoseconds: 10_000_000) }
    XCTAssertFalse(sounds.isPlaying)
  }

  @MainActor
  func testYearReviewSoundRejectsUnknownIds() {
    let fake = FakeTimerAudioSession()
    let sounds = NativeYearReviewSounds(session: fake, isSessionInUse: { false })

    XCTAssertThrowsError(try sounds.play(soundId: "../gong"))
    XCTAssertTrue(fake.categories.isEmpty)
  }

  func testTimerSoundIdMapsToFileNameAndFallsBackToDefault() {
    XCTAssertEqual(NativeTimerSounds.fileName(forSoundId: "gong"), "gong.wav")
    XCTAssertEqual(NativeTimerSounds.fileName(forSoundId: "digital_alarm"), "digital_alarm.wav")
    XCTAssertNil(NativeTimerSounds.fileName(forSoundId: "system"))
    XCTAssertEqual(NativeTimerSounds.fileName(forSoundId: "unknown"), "digital_alarm.wav")
    XCTAssertEqual(NativeTimerSounds.fileName(forSoundId: "../gong"), "digital_alarm.wav")
    XCTAssertEqual(NativeTimerSounds.resolvedSoundId(""), "digital_alarm")
  }

  func testPauseNotificationTriggerUsesExactTargetWithoutRounding() throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let target = Int64(now.timeIntervalSince1970 * 1000) + 90_250
    let interval = try XCTUnwrap(
      NativeTimerNotifications.triggerInterval(targetAtUtcEpochMilliseconds: target, now: now)
    )
    XCTAssertEqual(interval, 90.25, accuracy: 0.0001)

    let subSecond = Int64(now.timeIntervalSince1970 * 1000) + 300
    XCTAssertEqual(
      try XCTUnwrap(NativeTimerNotifications.triggerInterval(targetAtUtcEpochMilliseconds: subSecond, now: now)),
      0.3,
      accuracy: 0.0001
    )
  }

  func testExternalUrlAllowsOnlyHttpsWithHost() {
    XCTAssertEqual(
      GainerMobilePlatform.allowedExternalUrl("https://api.gainer.example/datenschutz"),
      URL(string: "https://api.gainer.example/datenschutz")
    )
    XCTAssertEqual(
      GainerMobilePlatform.allowedExternalUrl("HTTPS://api.gainer.example/datenschutz")?.scheme,
      "https"
    )
    XCTAssertNil(GainerMobilePlatform.allowedExternalUrl("http://api.gainer.example/datenschutz"))
    XCTAssertNil(GainerMobilePlatform.allowedExternalUrl("file:///etc/passwd"))
    XCTAssertNil(GainerMobilePlatform.allowedExternalUrl("javascript:alert(1)"))
    XCTAssertNil(GainerMobilePlatform.allowedExternalUrl("https:///datenschutz"))
    XCTAssertNil(GainerMobilePlatform.allowedExternalUrl("not a url"))
  }

  func testPauseNotificationTriggerRejectsElapsedTarget() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let elapsed = Int64(now.timeIntervalSince1970 * 1000)
    XCTAssertNil(NativeTimerNotifications.triggerInterval(targetAtUtcEpochMilliseconds: elapsed, now: now))
    XCTAssertNil(NativeTimerNotifications.triggerInterval(targetAtUtcEpochMilliseconds: elapsed - 5_000, now: now))
  }

  private func notificationKey(for value: String) -> String {
    let digest = SHA256.hash(data: Data(value.utf8))
    return digest.map { String(format: "%02x", $0) }.joined()
  }
}

private final class FakeTimerAudioSession: TimerAudioSessionControlling {
  struct FakeError: Error {}

  var failActivation = false
  private(set) var categories: [(category: AVAudioSession.Category, mode: AVAudioSession.Mode, options: AVAudioSession.CategoryOptions)] = []
  private(set) var activations: [(active: Bool, options: AVAudioSession.SetActiveOptions)] = []

  func setCategory(
    _ category: AVAudioSession.Category, mode: AVAudioSession.Mode, options: AVAudioSession.CategoryOptions
  ) throws {
    categories.append((category, mode, options))
  }

  func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws {
    activations.append((active, options))
    if active && failActivation { throw FakeError() }
  }
}

@MainActor
private final class BlockingMobileRouteFlutterApi: MobileRouteFlutterApiProtocol {
  let firstDispatchStarted = XCTestExpectation(description: "first native route dispatched")
  let secondDispatchStarted = XCTestExpectation(description: "replacement native route dispatched")
  private(set) var routes: [PlatformRoute] = []
  private var firstDispatchContinuation: CheckedContinuation<Void, Never>?

  func dispatchRoute(route routeArg: PlatformRoute) async throws {
    routes.append(routeArg)
    if routes.count == 1 {
      firstDispatchStarted.fulfill()
      await withCheckedContinuation { continuation in
        firstDispatchContinuation = continuation
      }
    } else if routes.count == 2 {
      secondDispatchStarted.fulfill()
    }
  }

  func resumeFirstDispatch() {
    firstDispatchContinuation?.resume()
    firstDispatchContinuation = nil
  }
}

/// Ersatz für die Abfrage von Uhrproben (#820); `samplesExist` nil wirft wie ein Lesefehler.
private final class FakeWatchSampleStore: NativeWatchSampleChecking {
  struct Question {
    let type: HKQuantityType
    let start: Date
    let end: Date
    let scope: NativeWatchSampleScope
  }

  let samplesExist: Bool?
  private(set) var asked: [Question] = []

  init(samplesExist: Bool?) {
    self.samplesExist = samplesExist
  }

  func watchSamplesExist(
    type: HKQuantityType, start: Date, end: Date, scope: NativeWatchSampleScope
  ) async throws -> Bool {
    asked.append(Question(type: type, start: start, end: end, scope: scope))
    guard let samplesExist else { throw NativeHealthKitError.saveFailed }
    return samplesExist
  }
}

private final class FakeSessionKeychainStore: SessionKeychainStore {
  var values: [String: Data] = [:]
  var deletedServices: [String] = []
  var lastAccessibility: SessionKeychainAccessibility?
  var lastAccount: String?
  var lastService: String?
  var writeError: Error?

  func read(service: String, account: String) throws -> Data? {
    values["\(service)|\(account)"]
  }

  func write(
    _ data: Data,
    service: String,
    account: String,
    accessibility: SessionKeychainAccessibility
  ) throws {
    if let writeError { throw writeError }
    values["\(service)|\(account)"] = data
    lastAccessibility = accessibility
    lastAccount = account
    lastService = service
  }

  func delete(service: String, account: String) throws {
    values.removeValue(forKey: "\(service)|\(account)")
  }

  func deleteAll(service: String) throws {
    deletedServices.append(service)
    values = values.filter { !$0.key.hasPrefix("\(service)|") }
  }
}

private enum TestFailure: Error {
  case writeRejected
}

private final class FakeInstallMarkerStore: InstallMarkerStore {
  private(set) var hasSeenCurrentInstall: Bool

  init(hasSeenCurrentInstall: Bool = false) {
    self.hasSeenCurrentInstall = hasSeenCurrentInstall
  }

  func markCurrentInstall() {
    hasSeenCurrentInstall = true
  }
}

private final class FakeLocalNotificationCenter: LocalNotificationCenter {
  var pending: [String: UNNotificationRequest] = [:]
  var removedDelivered: [String] = []
  var deliveredIdentifiers: [String] = []

  func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool { true }

  func notificationSettings() async -> UNNotificationSettings {
    await UNUserNotificationCenter.current().notificationSettings()
  }

  func add(_ request: UNNotificationRequest) async throws {
    pending[request.identifier] = request
  }

  func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
    identifiers.forEach { pending.removeValue(forKey: $0) }
  }

  func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
    removedDelivered.append(contentsOf: identifiers)
  }

  func pendingNotificationRequests() async -> [UNNotificationRequest] {
    Array(pending.values)
  }

  func deliveredNotificationIdentifiers() async -> [String] {
    deliveredIdentifiers
  }
}

/// Zustand der Trainings-Live-Aktivität mit Bedienzeile (#1188).
final class LiveActivityStateTests: XCTestCase {
  private typealias State = GainerWorkoutActivityAttributes.ContentState

  private static let now = Date(timeIntervalSince1970: 1_800_000_000)

  private static func state(
    weightKg: Double = 80, changedAtMs: Int64? = nil, restEndsAt: Date? = nil
  ) -> State {
    State(
      startedAt: now.addingTimeInterval(-600), timerPhase: restEndsAt == nil ? "ready" : "running",
      timerTargetAt: restEndsAt, pausedRemainingSeconds: nil, restDurationSeconds: nil,
      expired: false,
      detail: State.Detail(
        title: "Push", exerciseName: "Bankdrücken", setIndex: 2, setCount: 4, exerciseIndex: 1,
        exerciseCount: 3, targetText: nil,
        entry: GainerLiveSetEntry(
          setId: "s2",
          input: GainerWatchSetInput(
            exerciseKind: "strength", weightUnit: "kg", weightKg: weightKg, repetitions: 8,
            valuesChangedAtMs: changedAtMs))))
  }

  func testANewStateKeepsALaterAdjustment() throws {
    var shown = Self.state()
    var entry = try XCTUnwrap(shown.detail?.entry)
    XCTAssertTrue(entry.step(.weight, up: true, at: Self.now))
    shown.detail?.entry = entry
    shown.detail?.unconfirmed = true

    let kept = Self.state().adoptingEntry(of: shown)
    XCTAssertEqual(kept.detail?.entry?.input.weightKg, 82.5)
    XCTAssertNil(kept.detail?.unconfirmed, "ein Stand aus der App löscht den Hinweis")
    let changedLater = Self.state(weightKg: 90, changedAtMs: 1_800_000_000_001)
    XCTAssertEqual(changedLater.adoptingEntry(of: shown).detail?.entry?.input.weightKg, 90)
  }

  func testAReachedRestTargetCountsAsExpired() {
    let running = Self.state(restEndsAt: Self.now.addingTimeInterval(30))
    XCTAssertEqual(running.expiringRest(at: Self.now), running)
    let over = running.expiringRest(at: Self.now.addingTimeInterval(31))
    XCTAssertEqual(over.timerPhase, "expired")
    XCTAssertTrue(over.expired)
    XCTAssertNil(over.timerTargetAt)
  }

  /// Zustände einer früheren App-Version kennen die Bedienzeile nicht.
  func testStatesWithoutTheSetRowStayReadable() throws {
    let json = """
      {"startedAt":0,"timerPhase":"ready","expired":false,
       "detail":{"title":"Push","exerciseName":"Bankdrücken","setIndex":1,"setCount":3}}
      """
    let state = try JSONDecoder().decode(State.self, from: Data(json.utf8))
    XCTAssertNil(state.detail?.entry)
    XCTAssertNil(state.detail?.allSetsDone)
  }
}

/// Start bei gesperrtem iPhone: Die App liest die Sitzung erst nach dem Entsperren (#1208).
@MainActor
final class UnlockedDeviceTests: XCTestCase {
  private let center = NotificationCenter()
  private var available = false
  private var checked = false
  private var resumed = 0

  /// Beginnt zu warten und kehrt zurück, sobald die erste Prüfung gelaufen ist.
  private func startWaiting() async -> Task<Void, Never> {
    let task = Task { @MainActor in
      await GainerMobilePlatform.waitForUnlockedDevice(center: self.center) {
        self.checked = true
        return self.available
      }
      self.resumed += 1
    }
    while !checked { await Task.yield() }
    return task
  }

  private func settle() async {
    for _ in 0..<20 { await Task.yield() }
  }

  func testForegroundResumesOnceWithoutTheSystemNotification() async {
    let task = await startWaiting()

    // Noch gesperrt: Der Wechsel allein genügt nicht.
    center.post(name: UIApplication.willEnterForegroundNotification, object: nil)
    await settle()
    XCTAssertEqual(resumed, 0)

    available = true
    center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
    await task.value
    XCTAssertEqual(resumed, 1)

    center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    await settle()
    XCTAssertEqual(resumed, 1)
  }

  func testUnlockNotificationResumesInTheBackground() async {
    let task = await startWaiting()
    center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    await task.value
    XCTAssertEqual(resumed, 1)
  }
}
