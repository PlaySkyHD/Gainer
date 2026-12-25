import HealthKit
import XCTest
@testable import Runner

final class WatchHeartRateSourceTests: XCTestCase {
  private static func makeDefaults() throws -> (UserDefaults, String) {
    let suiteName = "WatchHeartRateSourceTests.\(UUID().uuidString)"
    return (try XCTUnwrap(UserDefaults(suiteName: suiteName)), suiteName)
  }

  @MainActor
  func testWatchSourceIsRememberedWithoutBluetooth() async throws {
    let (defaults, suiteName) = try Self.makeDefaults()
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let monitor = NativeHeartRateMonitor(defaults: defaults)
    let connected = try await monitor.connect(sensorId: NativeHeartRateMonitor.watchSensorId)
    XCTAssertTrue(connected)
    XCTAssertEqual(defaults.string(forKey: NativeHeartRateMonitor.storedSensorKey), "apple-watch")

    let status = monitor.status(afterSequence: 0)
    XCTAssertEqual(status.sensorId, "apple-watch")
    XCTAssertEqual(status.sensorName, "Apple Watch")
    XCTAssertEqual(status.connectionState, "idle")
    // Kein Central: Bluetooth bleibt unberührt.
    XCTAssertEqual(status.bluetoothState, "unknown")
  }

  @MainActor
  func testWatchValuesRunThroughTheSamePipelineAsStrapValues() async throws {
    let (defaults, suiteName) = try Self.makeDefaults()
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let monitor = NativeHeartRateMonitor(defaults: defaults)
    _ = try await monitor.connect(sensorId: NativeHeartRateMonitor.watchSensorId)
    let now = Date()
    await monitor.startMonitoring(Self.config(startedAt: now))
    XCTAssertEqual(monitor.status(afterSequence: 0).connectionState, "connecting")

    monitor.receiveWatchHeartRate(bpm: 128, at: now.addingTimeInterval(-1), now: now)
    monitor.receiveWatchHeartRate(bpm: 130, at: now, now: now)

    let status = monitor.status(afterSequence: 0)
    XCTAssertEqual(status.connectionState, "connected")
    XCTAssertEqual(status.latestBpm, 130)
    XCTAssertEqual(status.samples.map(\.bpm), [128, 130])
    XCTAssertEqual(status.samples.map(\.sequence), [1, 2])
    XCTAssertTrue(status.samples.allSatisfy { $0.rrIntervalsMs.isEmpty })
    await monitor.stopMonitoring(sessionId: "session-1")
  }

  @MainActor
  func testWatchValuesAreDroppedWhenStaleOutOfOrderOrNotTheSource() async throws {
    let (defaults, suiteName) = try Self.makeDefaults()
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let monitor = NativeHeartRateMonitor(defaults: defaults)
    let now = Date()
    // Gurt bzw. keine Quelle gemerkt: Watch-Werte zählen nicht.
    monitor.receiveWatchHeartRate(bpm: 120, at: now, now: now)
    XCTAssertNil(monitor.status(afterSequence: 0).latestBpm)

    _ = try await monitor.connect(sensorId: NativeHeartRateMonitor.watchSensorId)
    monitor.receiveWatchHeartRate(bpm: 120, at: now.addingTimeInterval(-61), now: now)
    XCTAssertNil(monitor.status(afterSequence: 0).latestBpm)

    monitor.receiveWatchHeartRate(bpm: 121, at: now, now: now)
    monitor.receiveWatchHeartRate(bpm: 122, at: now.addingTimeInterval(-2), now: now)
    monitor.receiveWatchHeartRate(bpm: 400, at: now.addingTimeInterval(1), now: now)
    XCTAssertEqual(monitor.status(afterSequence: 0).latestBpm, 121)
  }

  @MainActor
  func testDelayedWatchValuesCountAndConnectionFollowsReceiveTime() async throws {
    let (defaults, suiteName) = try Self.makeDefaults()
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let monitor = NativeHeartRateMonitor(defaults: defaults)
    _ = try await monitor.connect(sensorId: NativeHeartRateMonitor.watchSensorId)
    let now = Date()
    await monitor.startMonitoring(Self.config(startedAt: now.addingTimeInterval(-120)))

    // Mit ausgeschaltetem Display kommt ein Wert verspätet an: Er zählt, die Uhr gilt als verbunden.
    monitor.receiveWatchHeartRate(bpm: 62, at: now.addingTimeInterval(-40), now: now)
    XCTAssertEqual(monitor.status(afterSequence: 0).latestBpm, 62)
    XCTAssertEqual(monitor.watchConnectionState(now: now), "connected")
    XCTAssertEqual(
      monitor.watchConnectionState(now: now.addingTimeInterval(NativeHeartRateMonitor.watchConnectedSeconds)),
      "connected")
    XCTAssertEqual(
      monitor.watchConnectionState(
        now: now.addingTimeInterval(NativeHeartRateMonitor.watchConnectedSeconds + 1)),
      "reconnecting")
    await monitor.stopMonitoring(sessionId: "session-1")
    XCTAssertEqual(
      monitor.watchConnectionState(
        now: now.addingTimeInterval(NativeHeartRateMonitor.watchConnectedSeconds + 1)),
      "idle")
  }

  @MainActor
  func testDelayedWatchValueDoesNotCountAsSignalLoss() async throws {
    let (defaults, suiteName) = try Self.makeDefaults()
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let monitor = NativeHeartRateMonitor(defaults: defaults)
    _ = try await monitor.connect(sensorId: NativeHeartRateMonitor.watchSensorId)
    let now = Date()
    await monitor.startMonitoring(Self.config(startedAt: now.addingTimeInterval(-120)))

    // Messzeit 40 s zurück, also älter als die 30 s des Zonenalarms: Der Alarm wertet die
    // Empfangszeit aus und meldet keinen Signalverlust; die Probe behält ihre Messzeit.
    monitor.receiveWatchHeartRate(bpm: 62, at: now.addingTimeInterval(-40), now: now)
    let status = monitor.status(afterSequence: 0)
    XCTAssertEqual(status.zoneState, "none")
    XCTAssertEqual(
      status.samples.last?.atUtcEpochMilliseconds,
      Int64((now.addingTimeInterval(-40).timeIntervalSince1970 * 1000).rounded()))
    await monitor.stopMonitoring(sessionId: "session-1")
  }

  @MainActor
  func testDisconnectForgetsTheWatch() async throws {
    let (defaults, suiteName) = try Self.makeDefaults()
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let monitor = NativeHeartRateMonitor(defaults: defaults)
    _ = try await monitor.connect(sensorId: NativeHeartRateMonitor.watchSensorId)
    monitor.disconnect()
    XCTAssertNil(defaults.string(forKey: NativeHeartRateMonitor.storedSensorKey))
    XCTAssertNil(monitor.status(afterSequence: 0).sensorId)
  }

  @MainActor
  func testWatchStateRequiresSessionIdOutsideIdle() {
    XCTAssertNil(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(kind: "cardio", canCompleteSet: false)))
    XCTAssertNil(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(kind: "paused", sessionId: "s", canCompleteSet: false)))
    let idle = NativeWatchConnectivity.watchState(
      from: PlatformWatchState(kind: "idle", sessionId: "s", canCompleteSet: true))
    XCTAssertEqual(idle?.kind, .idle)
    XCTAssertNil(idle?.sessionId)

    let strength = NativeWatchConnectivity.watchState(
      from: PlatformWatchState(
        kind: "strength", sessionId: "w1", exerciseName: "Bankdrücken", setLabel: "Satz 2 von 4",
        canCompleteSet: true))
    // Ohne Satz-ID gibt es nichts abzuhaken.
    XCTAssertEqual(strength?.canCompleteSet, false)
  }

  func testWatchOffersLocalCloseOnlyWithoutReachablePhone() {
    let cardio = GainerWatchState(kind: .cardio, sessionId: "c1")
    // Ohne iPhone gibt es sonst keinen Ausweg aus der laufenden Sitzung der Uhr.
    XCTAssertTrue(cardio.offersLocalClose(phoneReachable: false, workoutRunning: true))
    for kind in [GainerWatchKind.recovery, .measurement, .strength] {
      let state = GainerWatchState(kind: kind, sessionId: "s1")
      XCTAssertTrue(state.offersLocalClose(phoneReachable: false, workoutRunning: true))
    }
    // Mit iPhone beendet „Beenden“ die Einheit dort; ohne laufende Sitzung ist nichts zu schließen.
    XCTAssertFalse(cardio.offersLocalClose(phoneReachable: true, workoutRunning: true))
    XCTAssertFalse(cardio.offersLocalClose(phoneReachable: false, workoutRunning: false))
    XCTAssertFalse(
      GainerWatchState.idle.offersLocalClose(phoneReachable: false, workoutRunning: true))
  }

  @MainActor
  func testWatchStateCarriesThePauseOnlyForCardio() throws {
    let paused = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(
          kind: "cardio", sessionId: "c1", startedAtUtcEpochMilliseconds: 1_800_000_000_000,
          canCompleteSet: false, pausedAtUtcEpochMilliseconds: 1_800_001_500_000, pausedSeconds: 140)))
    XCTAssertTrue(paused.isPaused)
    // 25:00 Uhrzeit bis zur offenen Pause, davor 2:20 Pause: 22:40 stehen still.
    XCTAssertEqual(paused.pausedElapsedSeconds, 1_360)
    XCTAssertEqual(paused.timerStart, Date(timeIntervalSince1970: 1_800_000_140))

    let strength = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(
          kind: "strength", sessionId: "w1", canCompleteSet: false,
          pausedAtUtcEpochMilliseconds: 1_800_001_500_000, pausedSeconds: 140)))
    XCTAssertFalse(strength.isPaused)
    XCTAssertNil(strength.pausedSeconds)
  }

  func testWatchPauseNeedsAReachablePhoneAndACardioSession() throws {
    let running = GainerWatchState(kind: .cardio, sessionId: "c1", startedAtMs: 1_800_000_000_000)
    XCTAssertFalse(running.isPaused)
    XCTAssertNil(running.pausedElapsedSeconds)
    XCTAssertEqual(running.timerStart, Date(timeIntervalSince1970: 1_800_000_000))
    XCTAssertTrue(running.canTogglePause(phoneReachable: true))
    XCTAssertFalse(running.canTogglePause(phoneReachable: false))
    XCTAssertFalse(
      GainerWatchState(kind: .recovery, sessionId: "c1").canTogglePause(phoneReachable: true))
    XCTAssertFalse(
      GainerWatchState(kind: .strength, sessionId: "w1").canTogglePause(phoneReachable: true))

    // Befehle reisen mit Session-ID über denselben Vertrag.
    let payload = try XCTUnwrap(GainerWatchWire.encode(GainerWatchMessage.command(.pause, sessionId: "c1")))
    let decoded = try XCTUnwrap(GainerWatchWire.decode(GainerWatchMessage.self, from: payload))
    XCTAssertEqual(decoded.command, .pause)
    XCTAssertEqual(decoded.sessionId, "c1")

    // Ein Zustand ohne Pausenfelder (ältere iPhone-App) bleibt lesbar.
    let legacy = try XCTUnwrap(
      GainerWatchWire.decodeData(
        GainerWatchState.self,
        from: Data(#"{"schemaVersion":1,"kind":"cardio","sessionId":"c1","zones":[],"canCompleteSet":false}"#.utf8)))
    XCTAssertFalse(legacy.isPaused)
  }

  func testWatchMessagesRoundTripAndRejectImplausibleHeartRates() throws {
    let at = Date(timeIntervalSince1970: 1_800_000_000)
    let payload = try XCTUnwrap(GainerWatchWire.encode(GainerWatchMessage.heartRate(140, at: at)))
    let decoded = try XCTUnwrap(GainerWatchWire.decode(GainerWatchMessage.self, from: payload))
    XCTAssertEqual(decoded.validHeartRate?.bpm, 140)
    XCTAssertEqual(decoded.validHeartRate?.at, at)
    XCTAssertNil(GainerWatchMessage.heartRate(400, at: at).validHeartRate)
    XCTAssertNil(GainerWatchWire.decode(GainerWatchMessage.self, from: ["other": Data()]))

    let state = GainerWatchState(
      kind: .cardio, sessionId: "c1",
      zones: [
        GainerWatchZone(number: 1, lowerBpm: 100, upperBpm: 119),
        GainerWatchZone(number: 2, lowerBpm: 120, upperBpm: 139),
      ])
    XCTAssertNil(state.zone(for: 90))
    XCTAssertEqual(state.zone(for: 125), 2)
  }

  func testWorkoutConfigurationIsIndoorAndMatchesTheKind() throws {
    let running = try XCTUnwrap(
      NativeWatchConnectivity.workoutConfiguration(kind: "cardio", activityType: "Running"))
    XCTAssertEqual(running.activityType, .running)
    XCTAssertEqual(running.locationType, .indoor)
    XCTAssertEqual(
      NativeWatchConnectivity.workoutConfiguration(kind: "strength", activityType: nil)?.activityType,
      .traditionalStrengthTraining)
    XCTAssertEqual(
      NativeWatchConnectivity.workoutConfiguration(kind: "measurement", activityType: nil)?.activityType,
      .mindAndBody)
    XCTAssertNil(NativeWatchConnectivity.workoutConfiguration(kind: "other", activityType: nil))
  }

  func testMirroredWorkoutDataUsesTheSameMessageFormat() throws {
    let at = Date(timeIntervalSince1970: 1_800_000_000)
    let message = GainerWatchMessage.heartRate(64, at: at)
    let data = try XCTUnwrap(GainerWatchWire.encodeData(message))
    XCTAssertEqual(GainerWatchWire.decodeData(GainerWatchMessage.self, from: data), message)
    // WatchConnectivity transportiert dasselbe JSON unter dem Payload-Schlüssel. Die
    // Schlüsselreihenfolge von JSONEncoder ist nicht fest, daher dekodiert vergleichen.
    let payload = try XCTUnwrap(GainerWatchWire.encode(message))
    let wrapped = try XCTUnwrap(payload[GainerWatchWire.payloadKey] as? Data)
    XCTAssertEqual(GainerWatchWire.decodeData(GainerWatchMessage.self, from: wrapped), message)
    XCTAssertNil(GainerWatchWire.decodeData(GainerWatchMessage.self, from: Data("{".utf8)))
  }

  func testRunnerDeclaresNoWatchOnlyBackgroundMode() {
    // `workout-processing` gibt es nur unter watchOS; im iOS-Bundle lehnt die
    // App-Store-Validierung den Upload ab (Fehler 90112).
    let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []
    XCTAssertFalse(modes.contains("workout-processing"))
  }

  func testWorkoutsOfTheWatchAppCountAsOwn() {
    XCTAssertTrue(NativeHealthActivity.isOwnSource("xyz.gainer", ownBundle: "xyz.gainer"))
    XCTAssertTrue(NativeHealthActivity.isOwnSource("xyz.gainer.watchkitapp", ownBundle: "xyz.gainer"))
    XCTAssertFalse(NativeHealthActivity.isOwnSource("com.apple.health", ownBundle: "xyz.gainer"))
    XCTAssertFalse(NativeHealthActivity.isOwnSource("xyz.gainer.watchkitapp", ownBundle: nil))
  }

  private static func config(startedAt: Date) -> PlatformCardioMonitoringConfig {
    PlatformCardioMonitoringConfig(
      sessionId: "session-1",
      title: "Laufen",
      startedAtUtcEpochMilliseconds: Int64(startedAt.timeIntervalSince1970 * 1000),
      graceSeconds: 15,
      repeatSeconds: 60,
      warmupSeconds: 0,
      soundId: "bell",
      alertsEnabled: false,
      liveActivityEnabled: false
    )
  }
}

/// Energie und Distanz der Uhr (#831): Vertrag, Prüfung auf dem iPhone und Status.
final class WatchMetricsTests: XCTestCase {
  private static let at = Date(timeIntervalSince1970: 1_800_000_000)

  private static func metrics(
    _ sessionId: String = "c1", kcal: Double? = 212.4, meters: Double? = 3420, at: Date = at
  ) -> GainerWatchMetrics {
    GainerWatchMetrics(sessionId: sessionId, activeEnergyKcal: kcal, distanceMeters: meters, at: at)
  }

  private static func decode(_ json: String) throws -> GainerWatchMessage {
    try XCTUnwrap(GainerWatchWire.decodeData(GainerWatchMessage.self, from: Data(json.utf8)))
  }

  func testMetricsRoundTripForTheRunningSession() throws {
    let message = GainerWatchMessage.metrics(Self.metrics())
    let data = try XCTUnwrap(GainerWatchWire.encodeData(message))
    let decoded = try XCTUnwrap(GainerWatchWire.decodeData(GainerWatchMessage.self, from: data))

    XCTAssertEqual(decoded.validMetrics(for: "c1"), Self.metrics())
    XCTAssertNil(decoded.validHeartRate)
    XCTAssertNil(decoded.command)
  }

  func testCommandsCarryTheMetricsOfTheirSessionOnly() {
    let end = GainerWatchMessage.command(.end, sessionId: "c1", metrics: Self.metrics())
    XCTAssertEqual(end.command, .end)
    XCTAssertEqual(end.validMetrics(for: "c1"), Self.metrics())

    let foreign = GainerWatchMessage.command(.end, sessionId: "c1", metrics: Self.metrics("c0"))
    XCTAssertNil(foreign.validMetrics(for: "c1"))
    XCTAssertNil(foreign.activeEnergyKcal)
  }

  func testOldMessagesAndUnknownFieldsStillDecode() throws {
    let old = try Self.decode(#"{"schemaVersion":1,"command":"end","sessionId":"c1"}"#)
    XCTAssertEqual(old.command, .end)
    XCTAssertNil(old.validMetrics(for: "c1"))

    let future = try Self.decode(
      #"{"schemaVersion":1,"sessionId":"c1","activeEnergyKcal":80,"metricsAtMs":1800000000000,"elevationMeters":12}"#)
    XCTAssertEqual(future.validMetrics(for: "c1")?.activeEnergyKcal, 80)
    XCTAssertNil(future.validMetrics(for: "c1")?.distanceMeters)
  }

  func testImplausibleOrForeignValuesAreDroppedOneByOne() {
    XCTAssertNil(GainerWatchMessage.metrics(Self.metrics("c0")).validMetrics(for: "c1"))

    let negative = GainerWatchMessage.metrics(Self.metrics(kcal: -5)).validMetrics(for: "c1")
    XCTAssertNil(negative?.activeEnergyKcal)
    XCTAssertEqual(negative?.distanceMeters, 3420)

    let tooMuch = GainerWatchMessage.metrics(Self.metrics(kcal: 25_000, meters: 1_200_000))
    XCTAssertNil(tooMuch.validMetrics(for: "c1"))

    let notFinite = GainerWatchMessage.metrics(Self.metrics(kcal: Double.nan, meters: Double.infinity))
    XCTAssertNil(notFinite.validMetrics(for: "c1"))

    var withoutTime = GainerWatchMessage.metrics(Self.metrics())
    withoutTime.metricsAtMs = nil
    XCTAssertNil(withoutTime.validMetrics(for: "c1"))
  }

  func testPhoneTakesMetricsOnlyForARunningCardioOrStrengthSession() {
    let message = GainerWatchMessage.metrics(Self.metrics())
    let cardio = GainerWatchState(kind: .cardio, sessionId: "c1")
    let strength = GainerWatchState(kind: .strength, sessionId: "c1")
    let measurement = GainerWatchState(kind: .measurement, sessionId: "c1")
    let other = GainerWatchState(kind: .cardio, sessionId: "c2")

    XCTAssertEqual(NativeWatchConnectivity.metrics(in: message, for: cardio), Self.metrics())
    XCTAssertEqual(NativeWatchConnectivity.metrics(in: message, for: strength), Self.metrics())
    XCTAssertNil(NativeWatchConnectivity.metrics(in: message, for: measurement))
    XCTAssertNil(NativeWatchConnectivity.metrics(in: message, for: other))
    XCTAssertNil(NativeWatchConnectivity.metrics(in: message, for: .idle))
  }

  @MainActor
  func testMonitorKeepsTheLatestReadingPerSessionInTheStatus() throws {
    let suiteName = "WatchMetricsTests.\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let monitor = NativeHeartRateMonitor(defaults: defaults)
    let now = Self.at.addingTimeInterval(10)
    XCTAssertNil(monitor.status(afterSequence: 0).watchMetricsSessionId)

    monitor.receiveWatchMetrics(Self.metrics(kcal: 100, meters: 1600), now: now)
    monitor.receiveWatchMetrics(
      Self.metrics(kcal: 90, meters: 1500, at: Self.at.addingTimeInterval(-5)), now: now)
    var status = monitor.status(afterSequence: 0)
    XCTAssertEqual(status.watchActiveEnergyKcal, 100)
    XCTAssertEqual(status.watchDistanceMeters, 1600)
    XCTAssertEqual(status.watchMetricsSessionId, "c1")
    XCTAssertEqual(status.watchMetricsAtUtcEpochMilliseconds, 1_800_000_000_000)

    // Ein Stand aus der Zukunft gilt zur Empfangszeit; eine andere Einheit ersetzt den Stand.
    monitor.receiveWatchMetrics(
      Self.metrics(kcal: 110, meters: nil, at: now.addingTimeInterval(30)), now: now)
    XCTAssertEqual(
      monitor.status(afterSequence: 0).watchMetricsAtUtcEpochMilliseconds, 1_800_000_010_000)
    monitor.receiveWatchMetrics(Self.metrics("w1", kcal: 5, meters: nil, at: Self.at), now: now)
    status = monitor.status(afterSequence: 0)
    XCTAssertEqual(status.watchMetricsSessionId, "w1")
    XCTAssertEqual(status.watchActiveEnergyKcal, 5)
    XCTAssertNil(status.watchDistanceMeters)
  }
}

/// Die Watch-App fragt auf der Uhr dieselben Typen wie bisher, aus derselben Vertragsdatei.
final class WatchHealthTypesTests: XCTestCase {
  func testWatchRequestsWorkoutWriteAndReadsHeartRateEnergyAndDistance() {
    XCTAssertEqual(GainerHealthTypes.watchShare, [HKObjectType.workoutType()])
    XCTAssertEqual(
      GainerHealthTypes.watchRead,
      [
        HKQuantityType(.heartRate),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.distanceWalkingRunning),
        HKQuantityType(.distanceCycling),
      ])
  }

  func testWatchTypesAreAlsoPartOfThePhoneRequest() {
    XCTAssertTrue(GainerHealthTypes.watchShare.isSubset(of: GainerHealthTypes.phoneShare))
    XCTAssertTrue(GainerHealthTypes.watchRead.isSubset(of: GainerHealthTypes.phoneRead))
  }
}

/// Satzpunkte, Trainingsstand, Uhrwerte und Pausenbefehle (#821) auf dem Weg zwischen iPhone und Uhr.
final class WatchStateProgressTests: XCTestCase {
  func testSetProgressAndWatchValuesReachTheWatch() throws {
    let state = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(
          kind: "strength", sessionId: "w1", exerciseName: "Kniebeuge", setLabel: "Satz 3 von 4",
          setId: "s3", canCompleteSet: true, setPosition: 3, setCount: 4,
          setsDone: [true, true, false, false], isWarmup: false, nextIsNewExercise: true,
          allSetsDone: false, hasSets: true, activeEnergyKcal: 164, distanceMeters: nil)))
    XCTAssertEqual(state.setPosition, 3)
    XCTAssertEqual(state.setCount, 4)
    XCTAssertEqual(state.setsDone, [true, true, false, false])
    XCTAssertEqual(state.isWarmup, false)
    XCTAssertEqual(state.nextIsNewExercise, true)
    XCTAssertEqual(state.allSetsDone, false)
    XCTAssertEqual(state.hasSets, true)
    XCTAssertEqual(state.activeEnergyKcal, 164)
    XCTAssertNil(state.distanceMeters)
    XCTAssertTrue(state.acceptsRestCommands)
  }

  func testInconsistentSetProgressIsDropped() throws {
    for (position, count, done) in [
      (Int64(5), Int64(4), [true, true, false, false]),
      (Int64(0), Int64(4), [false, false, false, false]),
      (Int64(1), Int64(3), [false, false]),
      (Int64(1), Int64(101), Array(repeating: false, count: 101)),
    ] {
      let state = try XCTUnwrap(
        NativeWatchConnectivity.watchState(
          from: PlatformWatchState(
            kind: "strength", sessionId: "w1", setId: "s1", canCompleteSet: false,
            setPosition: position, setCount: count, setsDone: done, hasSets: true)))
      XCTAssertNil(state.setPosition)
      XCTAssertNil(state.setCount)
      XCTAssertNil(state.setsDone)
      // Der Trainingsstand bleibt, nur die Satzpunkte fallen weg.
      XCTAssertEqual(state.hasSets, true)
    }
  }

  func testWatchValuesMustBePlausibleAndBelongToCardioOrStrength() throws {
    let cardio = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(
          kind: "cardio", sessionId: "c1", canCompleteSet: false, activeEnergyKcal: 212,
          distanceMeters: 3_420)))
    XCTAssertEqual(cardio.activeEnergyKcal, 212)
    XCTAssertEqual(cardio.distanceMeters, 3_420)
    // Satzfelder gehören nur zum Krafttraining.
    XCTAssertNil(cardio.hasSets)

    let implausible = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(
          kind: "cardio", sessionId: "c1", canCompleteSet: false, activeEnergyKcal: -5,
          distanceMeters: 1_200_000)))
    XCTAssertNil(implausible.activeEnergyKcal)
    XCTAssertNil(implausible.distanceMeters)

    let recovery = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: PlatformWatchState(
          kind: "recovery", sessionId: "c1", canCompleteSet: false, hasSets: true,
          activeEnergyKcal: 212)))
    XCTAssertNil(recovery.activeEnergyKcal)
    XCTAssertNil(recovery.hasSets)
  }

  @MainActor
  func testRestCommandsPassTheirDeltaToDart() throws {
    let connectivity = NativeWatchConnectivity()
    connectivity.receive(GainerWatchMessage.command(.adjustRest, sessionId: "w1", deltaSeconds: 15))
    connectivity.receive(GainerWatchMessage.command(.endRest, sessionId: "w1"))
    let commands = connectivity.takeCommands()
    XCTAssertEqual(commands.map(\.type), ["adjustRest", "endRest"])
    XCTAssertEqual(commands.map(\.deltaSeconds), [15, nil])
    XCTAssertEqual(commands.map(\.sessionId), ["w1", "w1"])
  }

  // MARK: - Kronen-Eingabe (#832)

  private static func strengthState(_ input: PlatformWatchSetInput?) -> PlatformWatchState {
    PlatformWatchState(
      kind: "strength", sessionId: "w1", setId: "s3", canCompleteSet: true, setInput: input)
  }

  func testSetInputReachesTheWatchOnlyForAnOpenStrengthSet() throws {
    let input = PlatformWatchSetInput(
      exerciseKind: "assisted", weightUnit: "lbs", weightKg: 20, repetitions: 8,
      previousText: "20 kg × 8", valuesChangedAtUtcEpochMilliseconds: 1_800_000_000_000)
    let state = try XCTUnwrap(NativeWatchConnectivity.watchState(from: Self.strengthState(input)))
    XCTAssertEqual(
      state.setInput,
      GainerWatchSetInput(
        exerciseKind: "assisted", weightUnit: "lbs", weightKg: 20, repetitions: 8,
        previousText: "20 kg × 8", valuesChangedAtMs: 1_800_000_000_000))

    var withoutSet = Self.strengthState(input)
    withoutSet.setId = nil
    withoutSet.canCompleteSet = false
    XCTAssertNil(NativeWatchConnectivity.watchState(from: withoutSet)?.setInput)
    let cardio = PlatformWatchState(
      kind: "cardio", sessionId: "c1", canCompleteSet: false, setInput: input)
    XCTAssertNil(NativeWatchConnectivity.watchState(from: cardio)?.setInput)
  }

  func testTimedSetInputReachesTheWatch() throws {
    let state = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: Self.strengthState(
          PlatformWatchSetInput(
            exerciseKind: "carry", weightUnit: "kg", weightKg: 32, durationSeconds: 7_201,
            distanceMeters: 40))))
    let input = try XCTUnwrap(state.setInput)
    XCTAssertNil(input.durationSeconds, "über der Grenze")
    XCTAssertEqual(input.distanceMeters, 40)
  }

  func testImplausibleSetInputValuesAreEmpty() throws {
    for (weight, reps) in [(Double.nan, Int64(-1)), (-0.5, 10_001), (.infinity, 0), (10_000.5, 8)] {
      let state = try XCTUnwrap(
        NativeWatchConnectivity.watchState(
          from: Self.strengthState(
            PlatformWatchSetInput(
              exerciseKind: "strength", weightUnit: "kg", weightKg: weight, repetitions: reps,
              previousText: "", valuesChangedAtUtcEpochMilliseconds: 0))))
      let input = try XCTUnwrap(state.setInput)
      XCTAssertNil(input.weightKg, "\(weight)")
      XCTAssertEqual(input.repetitions, reps == 0 || reps == 8 ? Int(reps) : nil)
      XCTAssertNil(input.previousText)
      XCTAssertNil(input.valuesChangedAtMs)
    }
    // Eine unbekannte Übungsart reicht das iPhone durch; die Uhr zeigt dann keine Krone.
    let unknown = try XCTUnwrap(
      NativeWatchConnectivity.watchState(
        from: Self.strengthState(PlatformWatchSetInput(exerciseKind: "timed", weightUnit: "kg"))))
    XCTAssertEqual(unknown.setInput?.exerciseKind, "timed")
    XCTAssertNil(GainerWatchSetDraft.adopting(nil, state: unknown))
  }

  @MainActor
  func testCompleteSetPassesTheWatchValuesToDart() throws {
    let connectivity = NativeWatchConnectivity()
    connectivity.receive(
      GainerWatchMessage.command(
        .completeSet, sessionId: "w1", setId: "s3",
        values: GainerWatchSetValues(weightKg: 82.5, repetitions: 7, editedAtMs: 1_800_000_000_000)))
    connectivity.receive(
      GainerWatchMessage.command(
        .completeSet, sessionId: "w1", setId: "s3",
        values: GainerWatchSetValues(weightKg: nil, repetitions: 10, editedAtMs: 0)))
    connectivity.receive(GainerWatchMessage.command(.completeSet, sessionId: "w1", setId: "s3"))
    connectivity.receive(
      GainerWatchMessage.command(
        .completeSet, sessionId: "w1", setId: "s4",
        values: GainerWatchSetValues(weightKg: 32, durationSeconds: 45, distanceMeters: 40)))
    let commands = connectivity.takeCommands()
    XCTAssertEqual(commands.map(\.weightKg), [82.5, nil, nil, 32])
    XCTAssertEqual(commands.map(\.repetitions), [7, 10, nil, nil])
    XCTAssertEqual(commands.map(\.durationSeconds), [nil, nil, nil, 45])
    XCTAssertEqual(commands.map(\.distanceMeters), [nil, nil, nil, 40])
    XCTAssertEqual(commands.map(\.editedAtUtcEpochMilliseconds), [1_800_000_000_000, nil, nil, nil])
  }

  @MainActor
  func testCompleteSetWithANonFiniteWeightIsDropped() {
    let connectivity = NativeWatchConnectivity()
    var message = GainerWatchMessage.command(.completeSet, sessionId: "w1", setId: "s3")
    message.weightKg = .infinity
    message.repetitions = 8
    connectivity.receive(message)
    XCTAssertTrue(connectivity.takeCommands().isEmpty)

    // Werte gehören nur zu „Satz erledigt“.
    var end = GainerWatchMessage.command(.end, sessionId: "w1")
    end.weightKg = .nan
    connectivity.receive(end)
    let commands = connectivity.takeCommands()
    XCTAssertEqual(commands.map(\.type), ["end"])
    XCTAssertNil(commands.first?.weightKg)
  }
}

/// Eingang für Aufzeichnungen der Uhr (#845); keine echten Standortdaten.
final class WatchRecordingInboxTests: XCTestCase {
  private var directory: URL!
  private var inbox: WatchRecordingInbox!
  private let id = "6F9619FF-8B86-D011-B42D-00C04FC964FF"

  override func setUp() {
    super.setUp()
    directory = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    inbox = WatchRecordingInbox(directory: directory.appendingPathComponent("inbox"))
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: directory)
    super.tearDown()
  }

  private func source(_ text: String) throws -> URL {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent(UUID().uuidString)
    try Data(text.utf8).write(to: url)
    return url
  }

  func testAcceptMovesFileAndReplacesEarlierDelivery() throws {
    XCTAssertTrue(inbox.accept(try source("{\"a\":1}"), id: id))
    XCTAssertTrue(inbox.accept(try source("{\"a\":2}"), id: id))
    XCTAssertEqual(inbox.pendingJSON(), ["{\"a\":2}"])
    XCTAssertEqual(
      inbox.fileURL(for: id)?.lastPathComponent, "6f9619ff-8b86-d011-b42d-00c04fc964ff.json")
  }

  func testAcceptRejectsIdThatIsNoUuid() throws {
    XCTAssertFalse(inbox.accept(try source("{}"), id: "../outside"))
    XCTAssertEqual(inbox.pendingJSON(), [])
  }

  func testRemoveEmptiesInbox() throws {
    inbox.accept(try source("{}"), id: id)
    inbox.remove(id)
    XCTAssertEqual(inbox.pendingJSON(), [])
  }
}
