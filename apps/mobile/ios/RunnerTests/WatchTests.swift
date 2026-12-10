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

/// Die Watch-App fragt auf der Uhr dieselben Typen wie bisher, aus derselben Vertragsdatei.
final class WatchHealthTypesTests: XCTestCase {
  func testWatchRequestsWorkoutWriteAndHeartRateRead() {
    XCTAssertEqual(GainerHealthTypes.watchShare, [HKObjectType.workoutType()])
    XCTAssertEqual(GainerHealthTypes.watchRead, [HKQuantityType(.heartRate)])
  }

  func testWatchTypesAreAlsoPartOfThePhoneRequest() {
    XCTAssertTrue(GainerHealthTypes.watchShare.isSubset(of: GainerHealthTypes.phoneShare))
    XCTAssertTrue(GainerHealthTypes.watchRead.isSubset(of: GainerHealthTypes.phoneRead))
  }
}
