import 'package:flutter/services.dart';

import '../../../domain/models/cardio/cardio_draft.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../../domain/models/training/watch_metrics.dart';
import '../../../domain/models/widget/today_widget_snapshot.dart';
import '../native/rest_timer_alert_port.dart';
import 'generated/mobile_platform_api.dart';
import 'gps_track_platform.dart';
import 'live_set_platform.dart';
import 'pigeon_gps_track_platform.dart';
import 'pigeon_live_set_platform.dart';
import 'pigeon_watch_platform.dart';
import 'platform_ports.dart';

/// Routes user-initiated Apple system features through the typed Pigeon API.
class PigeonNativeFeaturesPlatform
    implements
        CapturePlatform,
        ScreenshotPicker,
        TimerNotificationPlatform,
        RestTimerAlertPort,
        HapticsPlatform,
        HealthPlatform,
        ExtensionSnapshotPlatform,
        LiveActivityPlatform,
        HeartRatePlatform,
        CardioHealthPlatform,
        HealthWorkoutSyncPlatform,
        DictationPlatform {
  PigeonNativeFeaturesPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  /// GPS-Aufzeichnung für Cardio draußen (#823) über dieselbe Pigeon-API.
  late final GpsTrackPlatform gpsTrack = PigeonGpsTrackPlatform(api: _api);

  /// „Satz erledigt“ der Live-Aktivität (#1188) über dieselbe Pigeon-API.
  late final LiveSetCommandPlatform liveSets = PigeonLiveSetPlatform(api: _api);

  Future<PlatformRoute?> readPendingRoute() => _api.readPendingRoute();

  Future<void> clearPendingRoute() => _api.clearPendingRoute();

  Future<void> retryPendingRoute() => _api.retryPendingRoute();

  @override
  Future<String?> scanBarcode() => _api.scanBarcode();

  @override
  Future<CapturedImage?> capturePhoto() async {
    final image = await _api.capturePhoto();
    if (image == null) return null;
    return CapturedImage(bytes: image.bytes, mimeType: image.mimeType);
  }

  @override
  Future<CapturedImage?> chooseImage() async {
    final image = await _api.chooseImage();
    if (image == null) return null;
    return CapturedImage(bytes: image.bytes, mimeType: image.mimeType);
  }

  @override
  Future<PickedImages> chooseImages({required int limit}) async {
    final picked = await _api.chooseImages(limit);
    return (
      images: [
        for (final image in picked.images)
          CapturedImage(bytes: image.bytes, mimeType: image.mimeType),
      ],
      unreadable: picked.unreadableCount,
    );
  }

  @override
  Future<DictationState> startDictation({required String localeId}) async =>
      _dictation(await _api.startDictation(localeId));

  @override
  Future<DictationState> readDictation() async =>
      _dictation(await _api.readDictation());

  @override
  Future<void> stopDictation() => _api.stopDictation();

  @override
  Future<void> cancelDictation() => _api.cancelDictation();

  static DictationState _dictation(PlatformDictationState state) =>
      DictationState(
        status: DictationStatus.values.firstWhere(
          (value) => value.name == state.status,
          orElse: () => DictationStatus.failed,
        ),
        transcript: state.transcript,
      );

  @override
  Future<void> perform(HapticIntent intent) =>
      _api.performHaptic(switch (intent) {
        HapticIntent.commit => 'commit',
        HapticIntent.timerComplete => 'timerComplete',
        HapticIntent.success => 'success',
      });

  @override
  Future<bool> requestPermission() => _api.requestNotificationPermission();

  @override
  Future<void> schedule({
    required String workoutId,
    required int generation,
    required DateTime targetAtUtc,
    required String soundId,
  }) {
    return _api.schedulePauseNotification(
      workoutId,
      generation,
      targetAtUtc.toUtc().millisecondsSinceEpoch,
      soundId,
    );
  }

  @override
  Future<void> playSound(String soundId) => _api.playTimerSound(soundId);

  @override
  Future<void> cancel(String workoutId) =>
      _api.cancelPauseNotifications(workoutId);

  @override
  Future<bool> isAvailable() => _api.isHealthDataAvailable();

  @override
  Future<bool> healthAuthorizationPending() =>
      _api.healthAuthorizationPending();

  @override
  Future<void> requestHealthAuthorization() =>
      _api.requestHealthAuthorization();

  @override
  Future<List<BodyCompositionSample>> readBodyFatPercentSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => _compositionSamples(
    await _api.readBodyFatPercentSamples(
      fromUtc.toUtc().millisecondsSinceEpoch,
      toUtc.toUtc().millisecondsSinceEpoch,
    ),
  );

  @override
  Future<List<BodyCompositionSample>> readLeanBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => _compositionSamples(
    await _api.readLeanBodyMassSamples(
      fromUtc.toUtc().millisecondsSinceEpoch,
      toUtc.toUtc().millisecondsSinceEpoch,
    ),
  );

  List<BodyCompositionSample> _compositionSamples(
    List<PlatformBodyCompositionSample> samples,
  ) => samples
      .map(
        (sample) => BodyCompositionSample(
          measuredAtUtc: DateTime.fromMillisecondsSinceEpoch(
            sample.measuredAtUtcEpochMilliseconds,
            isUtc: true,
          ),
          value: sample.value,
          sourceName: sample.sourceName,
          syncIdentifier: sample.syncIdentifier,
        ),
      )
      .toList(growable: false);

  @override
  Future<List<BodyMassSample>> readBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    final samples = await _api.readBodyMassSamples(
      fromUtc.toUtc().millisecondsSinceEpoch,
      toUtc.toUtc().millisecondsSinceEpoch,
    );
    return samples
        .map(
          (sample) => BodyMassSample(
            uuid: sample.uuid,
            measuredAtUtc: DateTime.fromMillisecondsSinceEpoch(
              sample.measuredAtUtcEpochMilliseconds,
              isUtc: true,
            ),
            weightKilograms: sample.weightKilograms,
            sourceName: sample.sourceName,
            syncIdentifier: sample.syncIdentifier,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<WaistSample>> readWaistSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => [
    for (final sample in await _api.readWaistSamples(
      fromUtc.toUtc().millisecondsSinceEpoch,
      toUtc.toUtc().millisecondsSinceEpoch,
    ))
      WaistSample(
        uuid: sample.uuid,
        measuredAtUtc: DateTime.fromMillisecondsSinceEpoch(
          sample.measuredAtUtcEpochMilliseconds,
          isUtc: true,
        ),
        centimeters: sample.centimeters,
        sourceName: sample.sourceName,
        syncIdentifier: sample.syncIdentifier,
      ),
  ];

  @override
  Future<int?> readStepCount({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) => _api.readStepCount(
    fromUtc.toUtc().millisecondsSinceEpoch,
    toUtc.toUtc().millisecondsSinceEpoch,
  );

  @override
  Future<HealthSleepWindow?> readSleep({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    final window = await _api.readSleep(
      fromUtc.toUtc().millisecondsSinceEpoch,
      toUtc.toUtc().millisecondsSinceEpoch,
    );
    if (window == null) return null;
    return HealthSleepWindow(
      bedtimeUtc: DateTime.fromMillisecondsSinceEpoch(
        window.bedtimeUtcEpochMilliseconds,
        isUtc: true,
      ),
      wakeUtc: DateTime.fromMillisecondsSinceEpoch(
        window.wakeUtcEpochMilliseconds,
        isUtc: true,
      ),
      asleepMinutes: window.asleepMinutes,
      sourceName: window.sourceName,
      fromGainer: window.fromGainer,
    );
  }

  @override
  Future<HealthWriteStatus> writeBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => _writeStatus(
    await _api.writeBodyMass(
      kilograms,
      measuredAtUtc.toUtc().millisecondsSinceEpoch,
      syncIdentifier,
    ),
  );

  @override
  Future<HealthWriteStatus> writeBodyFatPercent({
    required double percent,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => _writeStatus(
    await _api.writeBodyFatPercent(
      percent,
      measuredAtUtc.toUtc().millisecondsSinceEpoch,
      syncIdentifier,
    ),
  );

  @override
  Future<HealthWriteStatus> writeLeanBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => _writeStatus(
    await _api.writeLeanBodyMass(
      kilograms,
      measuredAtUtc.toUtc().millisecondsSinceEpoch,
      syncIdentifier,
    ),
  );

  @override
  Future<HealthWriteStatus> writeWaist({
    required double centimeters,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => _writeStatus(
    await _api.writeWaist(
      centimeters,
      measuredAtUtc.toUtc().millisecondsSinceEpoch,
      syncIdentifier,
    ),
  );

  @override
  Future<bool> deleteWaist(String syncIdentifier) =>
      _api.deleteWaist(syncIdentifier);

  @override
  Future<HealthWriteStatus> writeSleep({
    required DateTime bedtimeUtc,
    required DateTime wakeUtc,
    required String syncIdentifier,
  }) async => _writeStatus(
    await _api.writeSleep(
      bedtimeUtc.toUtc().millisecondsSinceEpoch,
      wakeUtc.toUtc().millisecondsSinceEpoch,
      syncIdentifier,
    ),
  );

  HealthWriteStatus _writeStatus(PlatformHealthWriteStatus status) =>
      switch (status) {
        PlatformHealthWriteStatus.saved => HealthWriteStatus.saved,
        PlatformHealthWriteStatus.alreadyPresent =>
          HealthWriteStatus.alreadyPresent,
        PlatformHealthWriteStatus.notAuthorized =>
          HealthWriteStatus.notAuthorized,
      };

  @override
  Future<WorkoutExportReceipt> exportCompletedWorkout(
    CompletedWorkoutHealthExport workout,
  ) async {
    final heartRate = workout.heartRate;
    final receipt = await _api.exportCompletedWorkout(
      PlatformCompletedWorkoutExport(
        accountId: workout.accountId,
        workoutId: workout.workoutId,
        syncVersion: workout.serverVersion,
        startedAtUtcEpochMilliseconds:
            workout.startedAtUtc.millisecondsSinceEpoch,
        completedAtUtcEpochMilliseconds:
            workout.completedAtUtc.millisecondsSinceEpoch,
        sampleIntervalSeconds: heartRate?.sampleIntervalSeconds,
        heartRateBpm: heartRate?.heartRateBpm,
        energyKcal: workout.energy.energyKcal,
        energyMethod: workout.energy.method?.wireName,
      ),
    );
    final status = switch (receipt.status) {
      'saved' => HealthExportStatus.saved,
      'alreadyPresent' => HealthExportStatus.alreadyPresent,
      _ => throw StateError('Unknown HealthKit export result.'),
    };
    return WorkoutExportReceipt(
      status: status,
      syncIdentifier: receipt.syncIdentifier,
      syncVersion: receipt.syncVersion,
    );
  }

  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) {
    return _api.publishNeutralExtensionSnapshot(
      snapshot.schemaVersion,
      snapshot.generation,
      snapshot.updatedAtUtc.toUtc().millisecondsSinceEpoch,
      snapshot.availableRoutes.toList(growable: false)..sort(),
    );
  }

  @override
  Future<void> publishToday(
    TodayWidgetSnapshot snapshot, {
    required int generation,
    required DateTime updatedAtUtc,
  }) => _api.publishTodaySnapshot(
    PlatformTodaySnapshot(
      schemaVersion: 1,
      generation: generation,
      updatedAtUtcEpochMilliseconds: updatedAtUtc
          .toUtc()
          .millisecondsSinceEpoch,
      valuesVisible: snapshot.valuesVisible,
      days: [
        for (final day in snapshot.days)
          PlatformTodayDay(localDate: day.localDate, planText: day.planText),
      ],
      weekDone: snapshot.week?.done,
      weekGoal: snapshot.week?.goal,
      energyTargetKcal: snapshot.energyTargetKcal,
      energyEatenKcal: snapshot.energyEatenKcal,
      proteinTargetGrams: snapshot.proteinTargetGrams,
      proteinEatenGrams: snapshot.proteinEatenGrams,
      proteinComplete: snapshot.proteinComplete,
    ),
  );

  @override
  Future<void> clear({required int minimumGeneration}) =>
      _api.clearExtensionSnapshot(minimumGeneration, false);

  @override
  Future<void> clearWithoutSession({required int minimumGeneration}) =>
      _api.clearExtensionSnapshot(minimumGeneration, true);

  @override
  Future<bool> start({required LiveActivityState state}) =>
      _api.startLiveActivity(_liveActivityPlatformState(state));

  @override
  Future<bool> update({required LiveActivityState state}) =>
      _api.updateLiveActivity(_liveActivityPlatformState(state));

  @override
  Future<void> end(String sessionId) => _api.endLiveActivity(sessionId);

  @override
  Future<void> endAll() => _api.endAllLiveActivities();

  @override
  Future<bool> isEnabled() => _api.areLiveActivitiesEnabled();

  @override
  Future<void> openSettings() => _api.openAppSettings();

  PlatformLiveActivityState _liveActivityPlatformState(
    LiveActivityState state,
  ) {
    final detail = state.detail;
    final entry = switch (detail?.controls) {
      final LiveSetEntry entry => entry,
      _ => null,
    };
    return PlatformLiveActivityState(
      sessionId: state.sessionId,
      timerPhase: state.timerPhase.name,
      startedAtUtcEpochMilliseconds: state.startedAtUtc
          .toUtc()
          .millisecondsSinceEpoch,
      expired: state.expired,
      staleAtUtcEpochMilliseconds: state.staleAtUtc
          .toUtc()
          .millisecondsSinceEpoch,
      timerTargetAtUtcEpochMilliseconds: state.timerTargetAtUtc
          ?.toUtc()
          .millisecondsSinceEpoch,
      pausedRemainingSeconds: state.pausedRemainingSeconds,
      restDurationSeconds: state.restDurationSeconds,
      detail: detail == null
          ? null
          : PlatformLiveActivityDetail(
              title: detail.title,
              exerciseName: detail.exerciseName,
              setIndex: detail.setIndex,
              setCount: detail.setCount,
              exerciseIndex: detail.exercise?.index,
              exerciseCount: detail.exercise?.count,
              targetText: detail.targetText,
              setId: entry?.setId,
              setInput: platformWatchSetInput(entry?.input),
              allSetsDone: detail.controls is LiveSetsDone,
            ),
    );
  }

  @override
  Future<HeartRateStatus> readStatus(int afterSequence) => _ble(() async {
    final status = await _api.readHeartRateStatus(afterSequence);
    return HeartRateStatus(
      bluetoothState:
          HeartRateBluetoothState.values
              .where((v) => v.name == status.bluetoothState)
              .firstOrNull ??
          HeartRateBluetoothState.unknown,
      connectionState:
          HeartRateConnectionState.values
              .where((v) => v.name == status.connectionState)
              .firstOrNull ??
          HeartRateConnectionState.idle,
      lastSequence: status.lastSequence,
      samples: [
        for (final sample in status.samples)
          CardioSample(
            sequence: sample.sequence,
            atUtc: DateTime.fromMillisecondsSinceEpoch(
              sample.atUtcEpochMilliseconds,
              isUtc: true,
            ),
            bpm: sample.bpm,
            rrIntervalsMs: sample.rrIntervalsMs,
          ),
      ],
      sensorId: status.sensorId,
      sensorName: status.sensorName,
      batteryPercent: status.batteryPercent,
      latestBpm: status.latestBpm,
      latestAtUtc: status.latestAtUtcEpochMilliseconds == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              status.latestAtUtcEpochMilliseconds!,
              isUtc: true,
            ),
      monitoringSessionId: status.monitoringSessionId,
      zoneState: HeartRateZoneState.values
          .where((v) => v.name == status.zoneState)
          .firstOrNull,
      liveActivityState: CardioLiveActivityState.values
          .where((v) => v.name == status.liveActivityState)
          .firstOrNull,
      watchMetrics: _watchMetrics(status),
    );
  });

  /// Stand der Uhr (#831); null ohne Session, Zeitpunkt oder Wert.
  static WatchMetricsReading? _watchMetrics(PlatformHeartRateStatus status) {
    final sessionId = status.watchMetricsSessionId;
    final atMs = status.watchMetricsAtUtcEpochMilliseconds;
    final energy = status.watchActiveEnergyKcal;
    final distance = status.watchDistanceMeters;
    if (sessionId == null || atMs == null || (energy ?? distance) == null) {
      return null;
    }
    return WatchMetricsReading(
      sessionId: sessionId,
      atUtc: DateTime.fromMillisecondsSinceEpoch(atMs, isUtc: true),
      activeEnergyKcal: energy,
      distanceMeters: distance,
    );
  }

  @override
  Future<List<HeartRateSensor>> scan(Duration duration) => _ble(() async {
    final sensors = await _api.scanHeartRateSensors(duration.inMilliseconds);
    return [
      for (final sensor in sensors)
        HeartRateSensor(
          id: sensor.id,
          name: sensor.name,
          isConnected: sensor.isConnected,
          signalStrength: sensor.signalStrength,
        ),
    ];
  });

  @override
  Future<bool> connect(String sensorId) =>
      _ble(() => _api.connectHeartRateSensor(sensorId));

  @override
  Future<void> disconnect() => _ble(_api.disconnectHeartRateSensor);

  @override
  Future<void> startMonitoring(HeartRateMonitoringConfig config) =>
      _ble(() => _api.startCardioMonitoring(_monitoringConfig(config)));

  @override
  Future<void> updateMonitoring(HeartRateMonitoringConfig config) =>
      _ble(() => _api.updateCardioMonitoring(_monitoringConfig(config)));

  @override
  Future<void> stopMonitoring(String sessionId) =>
      _ble(() => _api.stopCardioMonitoring(sessionId));

  PlatformCardioMonitoringConfig _monitoringConfig(
    HeartRateMonitoringConfig config,
  ) => PlatformCardioMonitoringConfig(
    sessionId: config.sessionId,
    title: config.title,
    startedAtUtcEpochMilliseconds: config.startedAtUtc
        .toUtc()
        .millisecondsSinceEpoch,
    graceSeconds: HeartRateMonitoringConfig.graceSeconds,
    repeatSeconds: HeartRateMonitoringConfig.repeatSeconds,
    warmupSeconds: config.warmupSeconds,
    soundId: config.soundId,
    alertsEnabled: config.alertsEnabled,
    liveActivityEnabled: config.liveActivityEnabled,
    zoneLowBpm: config.zoneLowBpm,
    zoneHighBpm: config.zoneHighBpm,
    pausedSeconds: config.pausedSeconds,
    targetDurationSeconds: config.targetDurationSeconds,
    pausedAtUtcEpochMilliseconds: config.pausedAtUtc
        ?.toUtc()
        .millisecondsSinceEpoch,
    phases: config.phases.isEmpty
        ? null
        : [
            for (final phase in config.phases)
              PlatformCardioPhase(
                startOffsetSeconds: phase.startOffsetSeconds,
                durationSeconds: phase.durationSeconds,
                name: phase.name,
                zoneLowBpm: phase.lowBpm,
                zoneHighBpm: phase.highBpm,
              ),
          ],
    voiceEnabled: config.voiceEnabled,
    voiceIntervalMinutes: config.voiceIntervalMinutes,
  );

  /// Übersetzt die Bluetooth-Fehlercodes der Plattform.
  Future<T> _ble<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (error) {
      final problem = switch (error.code) {
        'bluetooth_powered_off' => BluetoothProblem.poweredOff,
        'bluetooth_unauthorized' => BluetoothProblem.unauthorized,
        'bluetooth_unsupported' => BluetoothProblem.unsupported,
        _ => null,
      };
      if (problem == null) rethrow;
      throw BluetoothUnavailableException(problem);
    }
  }

  @override
  Future<HealthWorkoutWriteAccess> workoutWriteAccess() async =>
      switch (await _api.workoutWriteAccess()) {
        PlatformWorkoutWriteAccess.notDetermined =>
          HealthWorkoutWriteAccess.notDetermined,
        PlatformWorkoutWriteAccess.denied => HealthWorkoutWriteAccess.denied,
        PlatformWorkoutWriteAccess.authorized =>
          HealthWorkoutWriteAccess.authorized,
      };

  @override
  Future<bool> workoutSyncAuthorizationPending() =>
      _api.workoutSyncAuthorizationPending();

  @override
  Future<bool> deleteExportedWorkout(String syncIdentifier) =>
      _api.deleteExportedWorkout(syncIdentifier);

  @override
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export, {
    GpsTrack? route,
  }) async {
    final points = route == null || route.isEmpty ? null : route.points;
    // Höhen nur, wenn wenigstens ein Punkt eine hat (sonst null wie im Pigeon).
    final altitudes = route != null && route.hasAltitude
        ? [for (final point in route.points) point.altitudeDm]
        : null;
    final receipt = await _api.exportCardioSession(
      PlatformCardioExport(
        accountId: export.accountId,
        sessionId: export.sessionId,
        syncVersion: export.syncVersion,
        activityType: export.activityType,
        startedAtUtcEpochMilliseconds: export.startedAtUtc
            .toUtc()
            .millisecondsSinceEpoch,
        endedAtUtcEpochMilliseconds: export.endedAtUtc
            .toUtc()
            .millisecondsSinceEpoch,
        sampleIntervalSeconds: export.sampleIntervalSeconds,
        heartRateBpm: export.heartRateBpm,
        distanceKm: export.distanceKm,
        energyKcal: export.energyKcal,
        energyMethod: export.energyKcal == null
            ? null
            : export.energyMethod?.wireName,
        pauses: export.pauses.isEmpty
            ? null
            : [
                for (final pause in export.pauses) ...[
                  pause.startOffsetSeconds,
                  pause.endOffsetSeconds,
                ],
              ],
        trackOffsetsMs: points?.map((point) => point.offsetMs).toList(),
        trackLatitudesE6: points?.map((point) => point.latitudeE6).toList(),
        trackLongitudesE6: points?.map((point) => point.longitudeE6).toList(),
        trackAltitudesDm: altitudes,
      ),
    );
    return WorkoutExportReceipt(
      status: switch (receipt.status) {
        'saved' => HealthExportStatus.saved,
        'alreadyPresent' => HealthExportStatus.alreadyPresent,
        _ => throw StateError('Unknown HealthKit export result.'),
      },
      syncIdentifier: receipt.syncIdentifier,
      syncVersion: receipt.syncVersion,
      routeSaved: points == null ? null : receipt.routeSaved,
    );
  }
}
