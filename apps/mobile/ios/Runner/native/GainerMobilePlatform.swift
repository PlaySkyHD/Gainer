import Flutter
import Foundation
import SafariServices
import UIKit

@MainActor
final class GainerMobilePlatform: MobilePlatformApi {
  private let sessionKeychain: SecureSessionKeychain
  private let capture = NativeCapture()
  private let haptics = NativeHaptics()
  private let timerSounds: NativeTimerSounds
  private let yearReviewSounds: NativeYearReviewSounds
  private let timerNotifications: NativeTimerNotifications
  private let reminders = NativeReminders()
  private let health = NativeHealthKit()
  private let passkeys = NativePasskeys()
  private let webAuthentication = NativeWebAuthentication()
  private let heartRateMonitor: NativeHeartRateMonitor
  private let dictation = NativeDictation()
  private let extensionSnapshots = NativeExtensionSnapshotStore()
  private let routeStore = NativeExtensionSnapshotStore()
  private let gpsRecorder = GpsTrackRecorder()
  @available(iOS 17.0, *)
  private let liveActivities = NativeLiveActivities()
  private var pendingShare: CheckedContinuation<Void, Never>?

  /// Zuletzt gewähltes Erscheinungsbild aus „Mehr › Darstellung“. `SceneDelegate` setzt es
  /// auch auf Fenster, die erst nach der Wahl entstehen.
  static var interfaceStyle: UIUserInterfaceStyle = .unspecified

  init(sessionKeychain: SecureSessionKeychain = SecureSessionKeychain()) {
    self.sessionKeychain = sessionKeychain
    let sounds = NativeTimerSounds()
    self.timerSounds = sounds
    self.timerNotifications = NativeTimerNotifications(sounds: sounds)
    let monitor = NativeHeartRateMonitor(alerts: NativeCardioAlerts(sounds: sounds))
    self.heartRateMonitor = monitor
    self.yearReviewSounds = NativeYearReviewSounds(isSessionInUse: { sounds.isPlaying || monitor.isSpeaking })
    // Nach einem Prozessende ist die Überwachung weg; eine alte Cardio-Activity soll nicht stehen bleiben.
    Task { [heartRateMonitor] in await heartRateMonitor.endOrphanedLiveActivities() }
    // Pulswerte der Apple Watch laufen in denselben Monitor wie Gurtwerte.
    NativeWatchConnectivity.shared.attach(monitor: heartRateMonitor)
  }

  func getPlatformHealth() async throws -> PlatformHealthCheck {
    PlatformHealthCheck(available: true)
  }

  /// Startet iOS die App bei gesperrtem Gerät, etwa für „Satz erledigt“ der Live-Aktivität
  /// (#1188), ist der Schlüsselbund nicht lesbar. Ein Lesefehler gälte in Dart als verlorene
  /// Sitzung, und der Nutzer landete nach dem Entsperren auf der Anmeldung. Deshalb warten.
  ///
  /// Hielt iOS den Prozess an, kommt die Meldung über den Schlüsselbund womöglich nicht an. Der
  /// Wechsel in den Vordergrund prüft deshalb selbst nach (#1208).
  static func waitForUnlockedDevice(
    center: NotificationCenter,
    isAvailable: @MainActor () -> Bool
  ) async {
    // Erst beobachten, dann prüfen: Ein Entsperren dazwischen ginge sonst verloren.
    let (events, signal) = AsyncStream.makeStream(of: Bool.self)
    let observers = [
      (UIApplication.protectedDataDidBecomeAvailableNotification, true),
      (UIApplication.willEnterForegroundNotification, false),
      (UIApplication.didBecomeActiveNotification, false),
    ].map { name, unlocks in
      center.addObserver(forName: name, object: nil, queue: nil) { _ in signal.yield(unlocks) }
    }
    defer { observers.forEach { center.removeObserver($0) } }
    if isAvailable() { return }
    for await unlocks in events where unlocks || isAvailable() { return }
  }

  func readSessionCheckpoint(apiOrigin: String) async throws -> FlutterStandardTypedData? {
    await Self.waitForUnlockedDevice(center: .default) {
      UIApplication.shared.isProtectedDataAvailable
    }
    guard let checkpoint = try sessionKeychain.readCheckpoint(apiOrigin: apiOrigin) else {
      return nil
    }
    return FlutterStandardTypedData(bytes: checkpoint)
  }

  func writeSessionCheckpoint(
    apiOrigin: String,
    checkpoint: FlutterStandardTypedData
  ) async throws {
    try sessionKeychain.writeCheckpoint(checkpoint.data, apiOrigin: apiOrigin)
  }

  func clearSessionCheckpoint(apiOrigin: String) async throws {
    try sessionKeychain.clearCheckpoint(apiOrigin: apiOrigin)
  }

  func readPendingHandover(apiOrigin: String, accountId: String) async throws -> FlutterStandardTypedData? {
    guard let record = try sessionKeychain.readPendingHandover(
      apiOrigin: apiOrigin,
      accountId: accountId
    ) else {
      return nil
    }
    return FlutterStandardTypedData(bytes: record)
  }

  func writePendingHandover(
    apiOrigin: String,
    accountId: String,
    record: FlutterStandardTypedData
  ) async throws {
    try sessionKeychain.writePendingHandover(
      record.data,
      apiOrigin: apiOrigin,
      accountId: accountId
    )
  }

  func clearPendingHandover(apiOrigin: String, accountId: String) async throws {
    try sessionKeychain.clearPendingHandover(
      apiOrigin: apiOrigin,
      accountId: accountId
    )
  }

  func readPendingAccountRemovals() async throws -> [String] {
    try sessionKeychain.readPendingRemovals()
  }

  func addPendingAccountRemoval(accountId: String) async throws {
    try sessionKeychain.addPendingRemoval(accountId: accountId)
  }

  func removePendingAccountRemoval(accountId: String) async throws {
    try sessionKeychain.removePendingRemoval(accountId: accountId)
  }

  func scanBarcode() async throws -> String? {
    try await capture.scanBarcode()
  }

  func capturePhoto() async throws -> PlatformCapturedImage? {
    try await capture.capturePhoto()
  }

  func chooseImage() async throws -> PlatformCapturedImage? {
    try await capture.chooseImage()
  }

  func chooseImages(limit: Int64) async throws -> PlatformPickedImages {
    try await capture.chooseImages(limit: Int(limit))
  }

  func writeProgressPhoto(bytes: FlutterStandardTypedData, path: String) async throws {
    try await ProgressPhotoFile.write(bytes.data, to: path)
  }

  func performHaptic(intent: String) async throws {
    await haptics.perform(intent: intent)
  }

  func requestNotificationPermission() async throws -> Bool {
    try await timerNotifications.requestPermission()
  }

  func schedulePauseNotification(
    workoutId: String,
    generation: Int64,
    targetAtUtcEpochMilliseconds: Int64,
    soundId: String
  ) async throws {
    try await timerNotifications.schedule(
      workoutId: workoutId,
      generation: generation,
      targetAtUtcEpochMilliseconds: targetAtUtcEpochMilliseconds,
      soundId: soundId
    )
  }

  func playTimerSound(soundId: String) async throws {
    try timerSounds.play(soundId: soundId)
  }

  func playYearReviewSound(soundId: String) async throws {
    try yearReviewSounds.play(soundId: soundId)
  }

  func stopYearReviewSound() async throws {
    yearReviewSounds.stop()
  }

  func cancelPauseNotifications(workoutId: String) async throws {
    await timerNotifications.cancel(workoutId: workoutId)
  }

  func notificationPermission() async throws -> PlatformNotificationPermission {
    await reminders.permission()
  }

  func beginReminderSession() async throws -> Int64 {
    reminders.beginSession()
  }

  func replaceReminders(generation: Int64, reminders planned: [PlatformReminder], keepDelivered: [String]) async throws {
    try await reminders.replaceAll(generation: generation, reminders: planned, keepDelivered: keepDelivered)
  }

  func clearReminders(generation: Int64) async throws {
    try await reminders.clearAll(generation: generation)
  }

  func isHealthDataAvailable() async throws -> Bool {
    health.isAvailable()
  }

  func requestHealthAuthorization() async throws -> PlatformAuthorizationRequestResult {
    try await handleHealthKitErrors { try await health.requestHealthAuthorization() }
  }

  func healthAuthorizationPending() async throws -> Bool {
    try await handleHealthKitErrors { try await health.healthAuthorizationPending() }
  }

  func readBodyMassSamples(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64
  ) async throws -> [PlatformBodyMassSample] {
    let samples = try await handleHealthKitErrors {
      try await health.readBodyMassSamples(
        from: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000),
        to: Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000)
      )
    }
    return samples.map {
      PlatformBodyMassSample(
        uuid: $0.uuid,
        measuredAtUtcEpochMilliseconds: $0.measuredAtUtcEpochMilliseconds,
        weightKilograms: $0.weightKilograms,
        sourceName: $0.sourceName,
        syncIdentifier: $0.syncIdentifier
      )
    }
  }

  func readBodyFatPercentSamples(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64
  ) async throws -> [PlatformBodyCompositionSample] {
    let samples = try await handleHealthKitErrors {
      try await health.readBodyFatPercentSamples(
        from: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000),
        to: Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000)
      )
    }
    return samples.map {
      PlatformBodyCompositionSample(
        measuredAtUtcEpochMilliseconds: $0.measuredAtUtcEpochMilliseconds,
        value: $0.value,
        sourceName: $0.sourceName,
        syncIdentifier: $0.syncIdentifier
      )
    }
  }

  func readLeanBodyMassSamples(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64
  ) async throws -> [PlatformBodyCompositionSample] {
    let samples = try await handleHealthKitErrors {
      try await health.readLeanBodyMassSamples(
        from: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000),
        to: Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000)
      )
    }
    return samples.map {
      PlatformBodyCompositionSample(
        measuredAtUtcEpochMilliseconds: $0.measuredAtUtcEpochMilliseconds,
        value: $0.value,
        sourceName: $0.sourceName,
        syncIdentifier: $0.syncIdentifier
      )
    }
  }

  func readWaistSamples(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64
  ) async throws -> [PlatformWaistSample] {
    let samples = try await handleHealthKitErrors {
      try await health.readWaistSamples(
        from: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000),
        to: Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000)
      )
    }
    return samples.map {
      PlatformWaistSample(
        uuid: $0.uuid,
        measuredAtUtcEpochMilliseconds: $0.measuredAtUtcEpochMilliseconds,
        centimeters: $0.centimeters,
        sourceName: $0.sourceName,
        syncIdentifier: $0.syncIdentifier
      )
    }
  }

  func readStepCount(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64
  ) async throws -> Int64? {
    try await handleHealthKitErrors {
      try await health.readStepCount(
        from: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000),
        to: Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000)
      )
    }
  }

  func readSleep(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64
  ) async throws -> PlatformSleepWindow? {
    let window = try await handleHealthKitErrors {
      try await health.readSleep(
        from: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000),
        to: Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000)
      )
    }
    guard let window else { return nil }
    return PlatformSleepWindow(
      bedtimeUtcEpochMilliseconds: window.bedtimeUtcEpochMilliseconds,
      wakeUtcEpochMilliseconds: window.wakeUtcEpochMilliseconds,
      asleepMinutes: window.asleepMinutes,
      sourceName: window.sourceName,
      fromGainer: window.fromGainer
    )
  }

  func writeBodyMass(
    kilograms: Double,
    measuredAtUtcEpochMilliseconds: Int64,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    try await handleHealthKitErrors {
      try await health.writeBodyMass(
        kilograms: kilograms,
        measuredAt: Date(timeIntervalSince1970: Double(measuredAtUtcEpochMilliseconds) / 1000),
        syncIdentifier: syncIdentifier
      )
    }
  }

  func writeBodyFatPercent(
    percent: Double,
    measuredAtUtcEpochMilliseconds: Int64,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    try await handleHealthKitErrors {
      try await health.writeBodyFatPercent(
        percent: percent,
        measuredAt: Date(timeIntervalSince1970: Double(measuredAtUtcEpochMilliseconds) / 1000),
        syncIdentifier: syncIdentifier
      )
    }
  }

  func writeLeanBodyMass(
    kilograms: Double,
    measuredAtUtcEpochMilliseconds: Int64,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    try await handleHealthKitErrors {
      try await health.writeLeanBodyMass(
        kilograms: kilograms,
        measuredAt: Date(timeIntervalSince1970: Double(measuredAtUtcEpochMilliseconds) / 1000),
        syncIdentifier: syncIdentifier
      )
    }
  }

  func writeWaist(
    centimeters: Double,
    measuredAtUtcEpochMilliseconds: Int64,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    try await handleHealthKitErrors {
      try await health.writeWaist(
        centimeters: centimeters,
        measuredAt: Date(timeIntervalSince1970: Double(measuredAtUtcEpochMilliseconds) / 1000),
        syncIdentifier: syncIdentifier
      )
    }
  }

  func deleteWaist(syncIdentifier: String) async throws -> Bool {
    try await handleHealthKitErrors { try await health.deleteWaist(syncIdentifier: syncIdentifier) }
  }

  func writeSleep(
    bedtimeUtcEpochMilliseconds: Int64,
    wakeUtcEpochMilliseconds: Int64,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    try await handleHealthKitErrors {
      try await health.writeSleep(
        bedtime: Date(timeIntervalSince1970: Double(bedtimeUtcEpochMilliseconds) / 1000),
        wake: Date(timeIntervalSince1970: Double(wakeUtcEpochMilliseconds) / 1000),
        syncIdentifier: syncIdentifier
      )
    }
  }

  func exportCompletedWorkout(export: PlatformCompletedWorkoutExport) async throws -> PlatformWorkoutExportResult {
    let result = try await handleHealthKitErrors {
      try await health.exportCompletedWorkout(
        NativeCompletedWorkoutExport(
          accountId: export.accountId,
          workoutId: export.workoutId,
          syncVersion: export.syncVersion,
          startedAt: Date(timeIntervalSince1970: Double(export.startedAtUtcEpochMilliseconds) / 1000),
          completedAt: Date(timeIntervalSince1970: Double(export.completedAtUtcEpochMilliseconds) / 1000),
          // Ohne Reihe 0; der Export prüft das Intervall nur bei vorhandenen Werten.
          sampleIntervalSeconds: Int(clamping: export.sampleIntervalSeconds ?? 0),
          heartRateBpm: (export.heartRateBpm ?? []).map { Int(clamping: $0) },
          energyKcal: export.energyKcal,
          energyMethod: export.energyMethod
        ))
    }
    return PlatformWorkoutExportResult(
      status: result.status,
      syncIdentifier: result.syncIdentifier,
      syncVersion: result.syncVersion
    )
  }

  func publishNeutralExtensionSnapshot(
    schemaVersion: Int64,
    generation: Int64,
    updatedAtUtcEpochMilliseconds: Int64,
    availableRoutes: [String]
  ) async throws {
    guard schemaVersion <= Int64(Int.max), generation <= Int64(Int.max),
      let snapshot = GainerNeutralExtensionSnapshot(
        schemaVersion: Int(schemaVersion),
        generation: Int(generation),
        updatedAtUtcEpochMilliseconds: updatedAtUtcEpochMilliseconds,
        availableRoutes: availableRoutes
      )
    else { throw NativeExtensionSnapshotError.invalidSnapshot }
    try extensionSnapshots.publish(snapshot)
  }

  func publishTodaySnapshot(snapshot: PlatformTodaySnapshot) async throws {
    func int(_ value: Int64?) -> Int? { value.map { Int(clamping: $0) } }
    try extensionSnapshots.publish(
      GainerTodaySnapshot(
        schemaVersion: Int(clamping: snapshot.schemaVersion),
        generation: Int(clamping: snapshot.generation),
        updatedAtUtcEpochMilliseconds: snapshot.updatedAtUtcEpochMilliseconds,
        valuesVisible: snapshot.valuesVisible,
        days: snapshot.days.map {
          GainerTodaySnapshot.Day(localDate: $0.localDate, planText: $0.planText)
        },
        weekDone: int(snapshot.weekDone),
        weekGoal: int(snapshot.weekGoal),
        energyTargetKcal: int(snapshot.energyTargetKcal),
        energyEatenKcal: int(snapshot.energyEatenKcal),
        proteinTargetGrams: int(snapshot.proteinTargetGrams),
        proteinEatenGrams: int(snapshot.proteinEatenGrams),
        proteinComplete: snapshot.proteinComplete
      )
    )
  }

  func clearExtensionSnapshot(minimumGeneration: Int64, keepPendingRoute: Bool) async throws {
    guard minimumGeneration <= Int64(Int.max), minimumGeneration >= 0 else {
      throw NativeExtensionSnapshotError.invalidSnapshot
    }
    try extensionSnapshots.clear(
      minimumGeneration: Int(minimumGeneration),
      keepPendingRoute: keepPendingRoute
    )
  }

  func startLiveActivity(state: PlatformLiveActivityState) async throws -> Bool {
    guard #available(iOS 17.0, *) else { return false }
    return try await liveActivities.start(state)
  }

  func updateLiveActivity(state: PlatformLiveActivityState) async throws -> Bool {
    guard #available(iOS 17.0, *) else { return false }
    return try await liveActivities.update(state)
  }

  func endLiveActivity(sessionId: String) async throws {
    guard #available(iOS 17.0, *) else { return }
    await liveActivities.end(sessionId: sessionId)
  }

  func endAllLiveActivities() async throws {
    guard #available(iOS 17.0, *) else { return }
    await liveActivities.endAll()
    GainerLiveSetActions.commands.cancelAll()
  }

  func takeLiveSetCommands() async throws -> [PlatformLiveSetCommand] {
    GainerLiveSetActions.takeCommands()
  }

  func finishLiveSetCommand(id: String, confirmed: Bool) async throws {
    GainerLiveSetActions.commands.finish(id, confirmed: confirmed)
  }

  func areLiveActivitiesEnabled() async throws -> Bool {
    guard #available(iOS 17.0, *) else { return false }
    return liveActivities.isEnabled
  }

  func readHeartRateStatus(afterSequence: Int64) async throws -> PlatformHeartRateStatus {
    heartRateMonitor.status(afterSequence: afterSequence)
  }

  func scanHeartRateSensors(durationMilliseconds: Int64) async throws -> [PlatformHeartRateSensor] {
    try await heartRateMonitor.scan(durationMilliseconds: durationMilliseconds)
  }

  func connectHeartRateSensor(sensorId: String) async throws -> Bool {
    try await heartRateMonitor.connect(sensorId: sensorId)
  }

  func disconnectHeartRateSensor() async throws {
    heartRateMonitor.disconnect()
  }

  func startCardioMonitoring(config: PlatformCardioMonitoringConfig) async throws {
    try Self.validate(cardioConfig: config)
    await heartRateMonitor.startMonitoring(config)
  }

  func updateCardioMonitoring(config: PlatformCardioMonitoringConfig) async throws {
    try Self.validate(cardioConfig: config)
    await heartRateMonitor.updateMonitoring(config)
  }

  func stopCardioMonitoring(sessionId: String) async throws {
    await heartRateMonitor.stopMonitoring(sessionId: sessionId)
  }

  func workoutWriteAccess() async throws -> PlatformWorkoutWriteAccess {
    health.workoutWriteAccess()
  }

  func workoutSyncAuthorizationPending() async throws -> Bool {
    try await handleHealthKitErrors { try await health.workoutSyncAuthorizationPending() }
  }

  func deleteExportedWorkout(syncIdentifier: String) async throws -> Bool {
    try await handleHealthKitErrors { try await health.deleteExportedWorkout(syncIdentifier: syncIdentifier) }
  }

  func exportCardioSession(export: PlatformCardioExport) async throws -> PlatformWorkoutExportResult {
    let result = try await handleHealthKitErrors {
      try await health.exportCardioSession(
        NativeCardioExport(
          accountId: export.accountId,
          sessionId: export.sessionId,
          syncVersion: export.syncVersion,
          activityType: export.activityType,
          startedAt: Date(timeIntervalSince1970: Double(export.startedAtUtcEpochMilliseconds) / 1000),
          completedAt: Date(timeIntervalSince1970: Double(export.endedAtUtcEpochMilliseconds) / 1000),
          sampleIntervalSeconds: Int(clamping: export.sampleIntervalSeconds),
          heartRateBpm: export.heartRateBpm.map { Int(clamping: $0) },
          distanceKm: export.distanceKm,
          energyKcal: export.energyKcal,
          // Eine ungerade Liste ergibt eine ungültige Pause; der Export lehnt sie ab.
          pauses: Self.cardioPauses(export.pauses ?? []),
          energyMethod: export.energyMethod,
          track: Self.cardioTrack(export)
        ))
    }
    return PlatformWorkoutExportResult(
      status: result.status,
      syncIdentifier: result.syncIdentifier,
      syncVersion: result.syncVersion,
      routeSaved: result.routeSaved
    )
  }

  /// Strecke des Exports (#823); nil ohne Punkte. Fehlen Breiten oder Längen, passen die Längen
  /// nicht, und der Export lehnt die Einheit ab.
  nonisolated static func cardioTrack(_ export: PlatformCardioExport) -> NativeCardioTrack? {
    guard let offsets = export.trackOffsetsMs, !offsets.isEmpty else { return nil }
    return NativeCardioTrack(
      offsetsMs: offsets,
      latitudesE6: export.trackLatitudesE6 ?? [],
      longitudesE6: export.trackLongitudesE6 ?? [],
      altitudesDm: export.trackAltitudesDm
    )
  }

  // MARK: - GPS (#823)

  func requestLocationPermission() async throws -> String {
    await gpsRecorder.requestPermission()
  }

  func locationAuthorization() async throws -> String {
    gpsRecorder.authorization()
  }

  func startGpsTrack(
    sessionId: String,
    activityType: String,
    startedAtUtcEpochMilliseconds: Int64,
    paused: Bool
  ) async throws {
    try gpsRecorder.start(
      sessionId: sessionId,
      activityType: activityType,
      startedAtMs: startedAtUtcEpochMilliseconds,
      paused: paused
    )
  }

  func pauseGpsTrack(sessionId: String) async throws {
    gpsRecorder.pause(sessionId: sessionId)
  }

  func resumeGpsTrack(sessionId: String) async throws {
    gpsRecorder.resume(sessionId: sessionId)
  }

  func stopGpsTrack(sessionId: String) async throws {
    gpsRecorder.stop(sessionId: sessionId)
  }

  func discardGpsTrack(sessionId: String) async throws {
    gpsRecorder.discard(sessionId: sessionId)
  }

  func readGpsTrack(sessionId: String, fromIndex: Int64) async throws -> PlatformGpsTrackStatus {
    gpsRecorder.read(sessionId: sessionId, fromIndex: fromIndex)
  }

  /// Kilometeransage und andere Sätze aus Dart über dieselbe Stimme wie die Zonenansagen.
  func speakCardioAnnouncement(text: String) async throws {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count <= 500 else {
      throw PigeonError(code: "invalid_announcement", message: "The announcement is too long.", details: nil)
    }
    heartRateMonitor.speakAnnouncement(trimmed)
  }

  func createPasskey(
    relyingPartyId: String,
    challenge: FlutterStandardTypedData,
    userId: FlutterStandardTypedData,
    userName: String
  ) async throws -> PlatformPasskeyRegistration? {
    guard let registration = try await passkeys.create(
      relyingPartyId: relyingPartyId,
      challenge: challenge.data,
      userId: userId.data,
      userName: userName
    ) else {
      return nil
    }
    guard let attestationObject = registration.rawAttestationObject else {
      throw PigeonError(code: "passkey_failed", message: "The passkey has no attestation object.", details: nil)
    }
    return PlatformPasskeyRegistration(
      credentialId: FlutterStandardTypedData(bytes: registration.credentialID),
      clientDataJson: FlutterStandardTypedData(bytes: registration.rawClientDataJSON),
      attestationObject: FlutterStandardTypedData(bytes: attestationObject)
    )
  }

  func assertPasskey(
    relyingPartyId: String,
    challenge: FlutterStandardTypedData
  ) async throws -> PlatformPasskeyAssertion? {
    guard let assertion = try await passkeys.assert(
      relyingPartyId: relyingPartyId,
      challenge: challenge.data
    ) else {
      return nil
    }
    return PlatformPasskeyAssertion(
      credentialId: FlutterStandardTypedData(bytes: assertion.credentialID),
      clientDataJson: FlutterStandardTypedData(bytes: assertion.rawClientDataJSON),
      authenticatorData: FlutterStandardTypedData(bytes: assertion.rawAuthenticatorData),
      signature: FlutterStandardTypedData(bytes: assertion.signature),
      userHandle: FlutterStandardTypedData(bytes: assertion.userID)
    )
  }

  func authenticateWebSession(url: String, callbackScheme: String) async throws -> String? {
    guard let target = URL(string: url), target.scheme == "https",
          !callbackScheme.isEmpty
    else {
      throw PigeonError(code: "invalid_web_authentication", message: "The sign-in URL is invalid.", details: nil)
    }
    return try await webAuthentication.authenticate(url: target, callbackScheme: callbackScheme)?.absoluteString
  }

  func startDictation(localeId: String) async throws -> PlatformDictationState {
    await dictation.start(localeId: localeId)
  }

  func readDictation() async throws -> PlatformDictationState {
    dictation.state
  }

  func stopDictation() async throws {
    dictation.stop()
  }

  func cancelDictation() async throws {
    dictation.cancel()
  }

  /// Prüft die Eingaben aus Dart: Zone 40–230 mit von < bis (beide Grenzen oder keine),
  /// Karenz 0–300 s, Wiederholung 10–3600 s, Aufwärmen 0–600 s, Phasen (siehe
  /// `arePhasesValid`) und Sprachintervall 0–60 min.
  nonisolated static func validate(cardioConfig config: PlatformCardioMonitoringConfig) throws {
    let zoneIsValid: Bool
    switch (config.zoneLowBpm, config.zoneHighBpm) {
    case (nil, nil):
      zoneIsValid = true
    case (let low?, let high?):
      zoneIsValid = (40...230).contains(low) && (40...230).contains(high) && low < high
    default:
      zoneIsValid = false
    }
    guard zoneIsValid,
      arePhasesValid(config.phases),
      config.voiceIntervalMinutes.map({ (0...60).contains($0) }) ?? true,
      !config.sessionId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      config.startedAtUtcEpochMilliseconds > 0,
      (0...300).contains(config.graceSeconds),
      (10...3600).contains(config.repeatSeconds),
      (0...600).contains(config.warmupSeconds),
      (0...(24 * 60 * 60)).contains(config.pausedSeconds ?? 0),
      config.pausedAtUtcEpochMilliseconds.map({ $0 >= config.startedAtUtcEpochMilliseconds }) ?? true,
      config.targetDurationSeconds.map({ (60...(180 * 60)).contains($0) }) ?? true
    else {
      throw PigeonError(
        code: "invalid_cardio_config",
        message: "The cardio monitoring configuration is invalid.",
        details: nil
      )
    }
  }

  /// Pausen aus der flachen Liste `[Beginn, Ende, …]`. Ein Rest ohne Ende ergibt eine leere,
  /// ungültige Pause, damit der Export die Einheit ablehnt statt Pausen zu verlieren.
  nonisolated static func cardioPauses(_ flat: [Int64]) -> [NativeCardioPause] {
    stride(from: 0, to: flat.count, by: 2).map { index in
      let start = Int(clamping: flat[index])
      let end = index + 1 < flat.count ? Int(clamping: flat[index + 1]) : start
      return NativeCardioPause(startOffsetSeconds: start, endOffsetSeconds: end)
    }
  }

  /// Höchstens 30 Phasen, je 30–3600 s, Versatz aufsteigend ohne Überlappung, Zone wie
  /// beim Zielbereich (beide Grenzen oder keine, 40–230, von < bis).
  nonisolated static func arePhasesValid(_ phases: [PlatformCardioPhase]?) -> Bool {
    guard let phases else { return true }
    guard phases.count <= 30 else { return false }
    var nextFreeOffset: Int64 = 0
    for phase in phases {
      guard phase.startOffsetSeconds >= nextFreeOffset,
        (30...3600).contains(phase.durationSeconds)
      else { return false }
      nextFreeOffset = phase.startOffsetSeconds + phase.durationSeconds
      switch (phase.zoneLowBpm, phase.zoneHighBpm) {
      case (nil, nil):
        continue
      case (let low?, let high?):
        guard (40...230).contains(low), (40...230).contains(high), low < high else { return false }
      default:
        return false
      }
    }
    return true
  }

  func openAppSettings() async throws {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    _ = await UIApplication.shared.open(url)
  }

  /// Hell oder Dunkel gilt für alle Fenster und damit auch für Share-Sheet, Kamera, Passkey- und
  /// Systemdialoge sowie die Tastatur; `unspecified` folgt wieder iOS.
  func setInterfaceStyle(style: PlatformInterfaceStyle) async throws {
    let interfaceStyle: UIUserInterfaceStyle
    switch style {
    case .unspecified:
      interfaceStyle = .unspecified
    case .light:
      interfaceStyle = .light
    case .dark:
      interfaceStyle = .dark
    }
    Self.interfaceStyle = interfaceStyle
    for case let windowScene as UIWindowScene in UIApplication.shared.connectedScenes {
      for window in windowScene.windows {
        window.overrideUserInterfaceStyle = interfaceStyle
      }
    }
  }

  func shareFile(path: String) async throws {
    guard pendingShare == nil else {
      throw PigeonError(code: "share_busy", message: "A share sheet is already open.", details: nil)
    }
    let url = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: url.path) else {
      throw PigeonError(code: "share_file_missing", message: "The file to share does not exist.", details: nil)
    }
    try await presentShareSheet(items: [url])
  }

  /// Teilt eine `https`-Adresse, etwa einen Teilen-Link, über das Teilen-Sheet. Andere Schemata
  /// und URLs ohne Host lehnt die Methode ab, ohne etwas zu öffnen.
  func shareUrl(url: String) async throws {
    guard pendingShare == nil else {
      throw PigeonError(code: "share_busy", message: "A share sheet is already open.", details: nil)
    }
    guard let target = Self.allowedExternalUrl(url) else {
      throw PigeonError(code: "invalid_url", message: "Only https URLs can be shared.", details: nil)
    }
    try await presentShareSheet(items: [target])
  }

  /// Zeigt das Teilen-Sheet über dem obersten Controller und kehrt zurück, sobald es geschlossen ist.
  private func presentShareSheet(items: [Any]) async throws {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    guard let presenter = top else {
      throw PigeonError(code: "share_unavailable", message: "The share sheet is unavailable.", details: nil)
    }
    let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
      popover.permittedArrowDirections = []
    }
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      pendingShare = continuation
      sheet.completionWithItemsHandler = { [weak self] _, _, _, _ in
        Task { @MainActor in self?.finishShare() }
      }
      presenter.present(sheet, animated: true)
    }
  }

  /// Zeigt eine `https`-Seite, etwa die Datenschutzerklärung, in einem Safari-View-Controller über
  /// der App. Andere Schemata und URLs ohne Host lehnt die Methode ab, ohne etwas zu öffnen.
  func openExternalUrl(url: String) async throws {
    guard let target = Self.allowedExternalUrl(url) else {
      throw PigeonError(code: "invalid_url", message: "Only https URLs can be opened.", details: nil)
    }
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    guard let presenter = top else {
      throw PigeonError(code: "external_url_unavailable", message: "The page cannot be shown.", details: nil)
    }
    presenter.present(SFSafariViewController(url: target), animated: true)
  }

  /// „1.4.0 (212)“ aus `CFBundleShortVersionString` und `CFBundleVersion`.
  func appVersion() async throws -> String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    let build = info?["CFBundleVersion"] as? String ?? "?"
    return "\(version) (\(build))"
  }

  /// Nur `https` mit Host; alles andere (z. B. `http`, `file`, `javascript`) ergibt nil.
  /// Das Schema wird kleingeschrieben, weil SFSafariViewController nur `http`/`https` annimmt.
  nonisolated static func allowedExternalUrl(_ value: String) -> URL? {
    guard var components = URLComponents(string: value),
      components.scheme?.lowercased() == "https",
      let host = components.host, !host.isEmpty
    else { return nil }
    components.scheme = "https"
    return components.url
  }

  /// Das Sheet kann den Abschluss mehrfach melden; fortgesetzt wird nur einmal.
  private func finishShare() {
    pendingShare?.resume()
    pendingShare = nil
  }

  func readPendingRoute() async throws -> PlatformRoute? {
    guard let route = try routeStore.readPendingRoute() else { return nil }
    return PlatformRoute(
      destination: route.destination,
      source: route.source,
      createdAtUtcEpochMilliseconds: route.createdAtUtcEpochMilliseconds
    )
  }

  func clearPendingRoute() async throws {
    try routeStore.clearPendingRoute()
  }

  func retryPendingRoute() async throws {
    await NativeRouteDispatcher.shared.dispatchPendingRoute()
  }

  private func handleHealthKitErrors<T>(
    _ operation: () async throws -> T
  ) async throws -> T {
    do {
      return try await operation()
    } catch let error as NativeHealthKitError {
      throw PigeonError(code: error.flutterCode, message: error.safeMessage, details: nil)
    }
  }
}
