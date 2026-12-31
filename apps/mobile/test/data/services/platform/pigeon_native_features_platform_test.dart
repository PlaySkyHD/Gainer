import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/live_set_platform.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_pause.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';

class _FakeMobilePlatformApi extends MobilePlatformApi {
  List<PlatformLiveSetCommand> liveSetCommands = const [];
  final List<(String, bool)> finishedLiveSetCommands = [];

  @override
  Future<List<PlatformLiveSetCommand>> takeLiveSetCommands() async =>
      liveSetCommands;

  @override
  Future<void> finishLiveSetCommand(String id, bool confirmed) async =>
      finishedLiveSetCommands.add((id, confirmed));

  String? barcode;
  PlatformCapturedImage? pickerImage;
  PlatformCapturedImage? cameraImage;
  final List<String> haptics = [];
  final List<(String, int, int, String)> scheduled = [];
  final List<String> sounds = [];
  final List<String> cancelled = [];
  bool permissionGranted = false;
  bool healthAvailable = true;
  bool authorizationPending = true;
  int healthAuthorizationRequests = 0;
  PlatformWorkoutWriteAccess workoutAccess =
      PlatformWorkoutWriteAccess.notDetermined;
  bool syncAuthorizationPending = false;
  final List<String> deletedWorkouts = [];
  List<PlatformBodyMassSample> bodyMassSamples = [];
  int? stepCount = 8432;
  PlatformSleepWindow? sleepWindow;
  PlatformHealthWriteStatus writeStatus = PlatformHealthWriteStatus.saved;
  final List<(double, int, String)> bodyMassWrites = [];
  final List<(int, int, String)> sleepWrites = [];
  final List<(int, int)> stepRanges = [];
  PlatformWorkoutExportResult exportResult = PlatformWorkoutExportResult(
    status: 'saved',
    syncIdentifier: 'gainer.health.workout.v1.opaque',
    syncVersion: 1,
  );
  final List<(int, int, int, List<String>)> snapshots = [];
  final List<PlatformTodaySnapshot> todaySnapshots = [];
  final List<(String, PlatformLiveActivityState)> liveActivityCalls = [];
  final List<String> endedActivities = [];
  int clearedSnapshots = 0;

  @override
  Future<String?> scanBarcode() async => barcode;

  @override
  Future<PlatformCapturedImage?> capturePhoto() async => cameraImage;

  @override
  Future<PlatformCapturedImage?> chooseImage() async => pickerImage;

  @override
  Future<PlatformPickedImages> chooseImages(int limit) async =>
      PlatformPickedImages(
        images: List.filled(limit, cameraImage!),
        unreadableCount: 1,
      );

  @override
  Future<void> performHaptic(String intent) async => haptics.add(intent);

  @override
  Future<bool> requestNotificationPermission() async => permissionGranted;

  @override
  Future<void> schedulePauseNotification(
    String workoutId,
    int generation,
    int targetAtUtcEpochMilliseconds,
    String soundId,
  ) async {
    scheduled.add((
      workoutId,
      generation,
      targetAtUtcEpochMilliseconds,
      soundId,
    ));
  }

  @override
  Future<void> playTimerSound(String soundId) async => sounds.add(soundId);

  @override
  Future<void> cancelPauseNotifications(String workoutId) async =>
      cancelled.add(workoutId);

  @override
  Future<bool> isHealthDataAvailable() async => healthAvailable;

  @override
  Future<PlatformAuthorizationRequestResult>
  requestHealthAuthorization() async {
    healthAuthorizationRequests++;
    return PlatformAuthorizationRequestResult.requestCompleted;
  }

  @override
  Future<bool> healthAuthorizationPending() async => authorizationPending;

  @override
  Future<List<PlatformBodyMassSample>> readBodyMassSamples(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  ) async => bodyMassSamples;

  List<PlatformBodyCompositionSample> bodyFatSamples = const [];
  List<PlatformBodyCompositionSample> leanBodyMassSamples = const [];

  @override
  Future<List<PlatformBodyCompositionSample>> readBodyFatPercentSamples(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  ) async => bodyFatSamples;

  @override
  Future<List<PlatformBodyCompositionSample>> readLeanBodyMassSamples(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  ) async => leanBodyMassSamples;

  @override
  Future<int?> readStepCount(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  ) async {
    stepRanges.add((fromUtcEpochMilliseconds, toUtcEpochMilliseconds));
    return stepCount;
  }

  @override
  Future<PlatformSleepWindow?> readSleep(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  ) async => sleepWindow;

  @override
  Future<PlatformHealthWriteStatus> writeBodyMass(
    double kilograms,
    int measuredAtUtcEpochMilliseconds,
    String syncIdentifier,
  ) async {
    bodyMassWrites.add((
      kilograms,
      measuredAtUtcEpochMilliseconds,
      syncIdentifier,
    ));
    return writeStatus;
  }

  @override
  Future<PlatformHealthWriteStatus> writeSleep(
    int bedtimeUtcEpochMilliseconds,
    int wakeUtcEpochMilliseconds,
    String syncIdentifier,
  ) async {
    sleepWrites.add((
      bedtimeUtcEpochMilliseconds,
      wakeUtcEpochMilliseconds,
      syncIdentifier,
    ));
    return writeStatus;
  }

  @override
  Future<PlatformWorkoutWriteAccess> workoutWriteAccess() async =>
      workoutAccess;

  @override
  Future<bool> workoutSyncAuthorizationPending() async =>
      syncAuthorizationPending;

  @override
  Future<bool> deleteExportedWorkout(String syncIdentifier) async {
    deletedWorkouts.add(syncIdentifier);
    return syncIdentifier.isNotEmpty;
  }

  final workoutExports = <PlatformCompletedWorkoutExport>[];

  @override
  Future<PlatformWorkoutExportResult> exportCompletedWorkout(
    PlatformCompletedWorkoutExport export,
  ) async {
    workoutExports.add(export);
    return exportResult;
  }

  @override
  Future<void> publishNeutralExtensionSnapshot(
    int schemaVersion,
    int generation,
    int updatedAtUtcEpochMilliseconds,
    List<String> availableRoutes,
  ) async => snapshots.add((
    schemaVersion,
    generation,
    updatedAtUtcEpochMilliseconds,
    availableRoutes,
  ));

  @override
  Future<void> publishTodaySnapshot(PlatformTodaySnapshot snapshot) async =>
      todaySnapshots.add(snapshot);

  @override
  Future<void> clearExtensionSnapshot(
    int minimumGeneration,
    bool keepPendingRoute,
  ) async {
    clearedSnapshots++;
  }

  @override
  Future<bool> startLiveActivity(PlatformLiveActivityState state) async {
    liveActivityCalls.add(('start', state));
    return true;
  }

  @override
  Future<bool> updateLiveActivity(PlatformLiveActivityState state) async {
    liveActivityCalls.add(('update', state));
    return true;
  }

  @override
  Future<void> endLiveActivity(String sessionId) async =>
      endedActivities.add(sessionId);

  @override
  Future<void> endAllLiveActivities() async => endedActivities.add('*');

  bool liveActivitiesEnabled = true;
  int settingsOpened = 0;

  @override
  Future<bool> areLiveActivitiesEnabled() async => liveActivitiesEnabled;

  @override
  Future<void> openAppSettings() async => settingsOpened++;

  final List<PlatformCardioMonitoringConfig> monitoringConfigs = [];
  final List<PlatformCardioExport> cardioExports = [];

  @override
  Future<void> updateCardioMonitoring(
    PlatformCardioMonitoringConfig config,
  ) async => monitoringConfigs.add(config);

  @override
  Future<PlatformWorkoutExportResult> exportCardioSession(
    PlatformCardioExport export,
  ) async {
    cardioExports.add(export);
    return exportResult;
  }

  PlatformHeartRateStatus heartRateStatus = PlatformHeartRateStatus(
    bluetoothState: 'unknown',
    connectionState: 'idle',
    lastSequence: 0,
    samples: const [],
  );

  @override
  Future<PlatformHeartRateStatus> readHeartRateStatus(
    int afterSequence,
  ) async => heartRateStatus;
}

void main() {
  test(
    'Cardio-Überwachung reicht Pausensumme und offene Pause durch',
    () async {
      final api = _FakeMobilePlatformApi();
      final platform = PigeonNativeFeaturesPlatform(api: api);
      final pausedAt = DateTime.utc(2026, 12, 9, 18, 20);

      await platform.updateMonitoring(
        HeartRateMonitoringConfig(
          sessionId: 'cardio-1',
          title: 'Rad-Ergometer',
          startedAtUtc: DateTime.utc(2026, 12, 9, 18),
          soundId: 'bell',
          pausedSeconds: 140,
          pausedAtUtc: pausedAt,
        ),
      );
      await platform.updateMonitoring(
        HeartRateMonitoringConfig(
          sessionId: 'cardio-1',
          title: 'Rad-Ergometer',
          startedAtUtc: DateTime.utc(2026, 12, 9, 18),
          soundId: 'bell',
        ),
      );

      final paused = api.monitoringConfigs.first;
      expect(paused.pausedSeconds, 140);
      expect(
        paused.pausedAtUtcEpochMilliseconds,
        pausedAt.millisecondsSinceEpoch,
      );
      final running = api.monitoringConfigs.last;
      expect(running.pausedSeconds, 0);
      expect(running.pausedAtUtcEpochMilliseconds, isNull);
    },
  );

  test('ausgeblendet erreicht kein Wert die App Group (#1150)', () async {
    final api = _FakeMobilePlatformApi();
    await PigeonNativeFeaturesPlatform(api: api).publishToday(
      TodayWidgetSnapshot.hidden,
      generation: 4,
      updatedAtUtc: DateTime.utc(2026, 10, 22, 10),
    );

    // Der native Vertrag weist ausgeblendete Stände mit Werten ab.
    final sent = api.todaySnapshots.single;
    expect(sent.generation, 4);
    expect(sent.valuesVisible, isFalse);
    expect(sent.days, isEmpty);
    expect([
      sent.weekDone,
      sent.weekGoal,
      sent.energyTargetKcal,
      sent.energyEatenKcal,
      sent.proteinTargetGrams,
      sent.proteinEatenGrams,
      sent.proteinComplete,
    ], everyElement(isNull));
  });

  test('Cardio-Export übergibt Pausen als Offset-Paare', () async {
    final api = _FakeMobilePlatformApi();
    final platform = PigeonNativeFeaturesPlatform(api: api);
    CardioHealthExport export({List<CardioPause> pauses = const []}) =>
        CardioHealthExport(
          accountId: 'account',
          sessionId: 'cardio-1',
          syncVersion: 1,
          activityType: 'IndoorCycling',
          startedAtUtc: DateTime.utc(2026, 12, 9, 18),
          endedAtUtc: DateTime.utc(2026, 12, 9, 18, 25),
          sampleIntervalSeconds: 5,
          heartRateBpm: const [120],
          pauses: pauses,
        );

    await platform.exportCardioSession(export());
    await platform.exportCardioSession(
      export(
        pauses: const [
          CardioPause(startOffsetSeconds: 600, endOffsetSeconds: 740),
          CardioPause(startOffsetSeconds: 800, endOffsetSeconds: 810),
        ],
      ),
    );

    expect(api.cardioExports.first.pauses, isNull);
    expect(api.cardioExports.last.pauses, [600, 740, 800, 810]);
  });

  test('Cardio-Export übergibt die Strecke in Spalten (#823)', () async {
    final api = _FakeMobilePlatformApi();
    final platform = PigeonNativeFeaturesPlatform(api: api);
    final export = CardioHealthExport(
      accountId: 'account',
      sessionId: 'cardio-1',
      syncVersion: 1,
      activityType: 'Running',
      startedAtUtc: DateTime.utc(2026, 12, 9, 18),
      endedAtUtc: DateTime.utc(2026, 12, 9, 18, 25),
      sampleIntervalSeconds: 5,
      heartRateBpm: const [120],
    );
    api.exportResult = PlatformWorkoutExportResult(
      status: 'saved',
      syncIdentifier: 'gainer.cardio.v1.x',
      syncVersion: 1,
      routeSaved: false,
    );

    // Synthetische Punkte am Nullpunkt.
    final withRoute = await platform.exportCardioSession(
      export,
      route: GpsTrack(const [
        GpsTrackPoint(offsetMs: 0, latitudeE6: 0, longitudeE6: 0),
        GpsTrackPoint(
          offsetMs: 1000,
          latitudeE6: 90,
          longitudeE6: 10,
          altitudeDm: 15,
        ),
      ]),
    );
    final sent = api.cardioExports.single;
    expect(sent.trackOffsetsMs, [0, 1000]);
    expect(sent.trackLatitudesE6, [0, 90]);
    expect(sent.trackLongitudesE6, [0, 10]);
    expect(sent.trackAltitudesDm, [null, 15]);
    expect(withRoute.routeSaved, isFalse);

    final flat = await platform.exportCardioSession(
      export,
      route: GpsTrack(const [
        GpsTrackPoint(offsetMs: 0, latitudeE6: 0, longitudeE6: 0),
      ]),
    );
    expect(api.cardioExports.last.trackAltitudesDm, isNull);
    expect(flat.routeSaved, isFalse);

    final without = await platform.exportCardioSession(export);
    expect(api.cardioExports.last.trackOffsetsMs, isNull);
    expect(api.cardioExports.last.trackLatitudesE6, isNull);
    expect(without.routeSaved, isNull);
  });

  test('Exporte übergeben Energie und Herkunft (#820)', () async {
    final api = _FakeMobilePlatformApi();
    final platform = PigeonNativeFeaturesPlatform(api: api);
    CardioHealthExport cardio({double? kcal, UnitEnergyMethod? method}) =>
        CardioHealthExport(
          accountId: 'account',
          sessionId: 'cardio-1',
          syncVersion: 1,
          activityType: 'IndoorCycling',
          startedAtUtc: DateTime.utc(2026, 12, 9, 18),
          endedAtUtc: DateTime.utc(2026, 12, 9, 18, 25),
          sampleIntervalSeconds: 5,
          heartRateBpm: const [120],
          energyKcal: kcal,
          energyMethod: method,
        );

    await platform.exportCardioSession(
      cardio(kcal: 366, method: UnitEnergyMethod.heartRate),
    );
    // Eine Methode ohne Energie geht nicht mit.
    await platform.exportCardioSession(cardio(method: UnitEnergyMethod.watch));
    await platform.exportCompletedWorkout(
      CompletedWorkoutHealthExport(
        accountId: 'account',
        workoutId: 'workout-1',
        status: 'completed',
        serverVersion: 3,
        startedAtUtc: DateTime.utc(2026, 12, 9, 17),
        completedAtUtc: DateTime.utc(2026, 12, 9, 17, 58),
        energy: const UnitEnergyValue(
          energyKcal: 200,
          method: UnitEnergyMethod.met,
          algorithm: UnitEnergy.algorithmVersion,
        ),
      ),
    );

    expect(api.cardioExports.first.energyKcal, 366);
    expect(api.cardioExports.first.energyMethod, 'heartRate');
    expect(api.cardioExports.last.energyMethod, isNull);
    expect(api.workoutExports.single.energyKcal, 200);
    expect(api.workoutExports.single.energyMethod, 'met');
  });

  test('Puls-Status bildet den Stand der Uhr ab (#831)', () async {
    final api = _FakeMobilePlatformApi();
    final platform = PigeonNativeFeaturesPlatform(api: api);
    PlatformHeartRateStatus status({
      double? kcal,
      double? meters,
      String? sessionId = 'c1',
      int? atMs = 1765368000000,
    }) => PlatformHeartRateStatus(
      bluetoothState: 'unknown',
      connectionState: 'connected',
      lastSequence: 0,
      samples: const [],
      watchActiveEnergyKcal: kcal,
      watchDistanceMeters: meters,
      watchMetricsSessionId: sessionId,
      watchMetricsAtUtcEpochMilliseconds: atMs,
    );

    api.heartRateStatus = status(kcal: 212.4, meters: 3420);
    final full = (await platform.readStatus(0)).watchMetrics;
    api.heartRateStatus = status(kcal: 150);
    final energyOnly = (await platform.readStatus(0)).watchMetrics;
    api.heartRateStatus = status();
    final empty = (await platform.readStatus(0)).watchMetrics;
    api.heartRateStatus = status(kcal: 10, sessionId: null);
    final withoutSession = (await platform.readStatus(0)).watchMetrics;
    api.heartRateStatus = status(kcal: 10, atMs: null);
    final withoutTime = (await platform.readStatus(0)).watchMetrics;

    expect(full?.sessionId, 'c1');
    expect(
      full?.atUtc,
      DateTime.fromMillisecondsSinceEpoch(1765368000000, isUtc: true),
    );
    expect(full?.activeEnergyKcal, 212.4);
    expect(full?.distanceMeters, 3420);
    expect(energyOnly?.activeEnergyKcal, 150);
    expect(energyOnly?.distanceMeters, isNull);
    expect(empty, isNull);
    expect(withoutSession, isNull);
    expect(withoutTime, isNull);
  });

  test('Screenshot-Auswahl reicht Grenze, Bilder und Fehler durch', () async {
    final api = _FakeMobilePlatformApi()
      ..cameraImage = PlatformCapturedImage(
        bytes: Uint8List.fromList([1, 2]),
        mimeType: 'image/jpeg',
      );
    final picked = await PigeonNativeFeaturesPlatform(api: api)
        .chooseImages(limit: 3);
    expect(picked.images, hasLength(3));
    expect(picked.images.first.bytes, [1, 2]);
    expect(picked.images.first.mimeType, 'image/jpeg');
    expect(picked.unreadable, 1);
  });

  test('timer and haptic ports map their stable values to Pigeon', () async {
    final api = _FakeMobilePlatformApi()..permissionGranted = true;
    final platform = PigeonNativeFeaturesPlatform(api: api);
    final target = DateTime.utc(2026, 10, 12, 9, 30);

    expect(await platform.requestPermission(), isTrue);
    await platform.schedule(
      workoutId: 'workout-opaque-id',
      generation: 7,
      targetAtUtc: target,
      soundId: 'gong',
    );
    await platform.playSound('chime');
    await platform.cancel('workout-opaque-id');
    await platform.perform(HapticIntent.commit);
    await platform.perform(HapticIntent.timerComplete);
    await platform.perform(HapticIntent.success);

    expect(api.scheduled, [
      ('workout-opaque-id', 7, target.millisecondsSinceEpoch, 'gong'),
    ]);
    expect(api.sounds, ['chime']);
    expect(api.cancelled, ['workout-opaque-id']);
    expect(api.haptics, ['commit', 'timerComplete', 'success']);
  });

  test(
    'HealthKit ports preserve samples and completed export identity',
    () async {
      final api = _FakeMobilePlatformApi()
        ..bodyMassSamples = [
          PlatformBodyMassSample(
            uuid: 'sample-id',
            measuredAtUtcEpochMilliseconds: 1_791_805_800_000,
            weightKilograms: 72.25,
            sourceName: 'Health',
          ),
        ];
      final platform = PigeonNativeFeaturesPlatform(api: api);
      final request = CompletedWorkoutHealthExport(
        accountId: 'd8ff16ea-672f-4ac3-a978-2666ee8b0a5f',
        workoutId: '849da1bf-4326-4bfb-b06e-80f994f80044',
        status: 'completed',
        serverVersion: 9,
        startedAtUtc: DateTime.utc(2026, 10, 12, 9),
        completedAtUtc: DateTime.utc(2026, 10, 12, 10),
      );

      expect(await platform.isAvailable(), isTrue);
      expect(await platform.healthAuthorizationPending(), isTrue);
      await platform.requestHealthAuthorization();
      expect(api.healthAuthorizationRequests, 1);
      api.authorizationPending = false;
      expect(await platform.healthAuthorizationPending(), isFalse);
      final samples = await platform.readBodyMassSamples(
        fromUtc: DateTime.utc(2026, 10, 1),
        toUtc: DateTime.utc(2026, 10, 12),
      );
      expect(samples.single.weightKilograms, 72.25);
      expect(samples.single.measuredAtUtc.isUtc, isTrue);
      final receipt = await platform.exportCompletedWorkout(request);
      expect(receipt.status, HealthExportStatus.saved);
      expect(receipt.syncIdentifier, startsWith('gainer.health.workout.v1.'));
      expect(receipt.syncVersion, 1);
      // Ohne Pulsreihe gehen keine Proben mit.
      expect(api.workoutExports.single.heartRateBpm, isNull);
      expect(api.workoutExports.single.sampleIntervalSeconds, isNull);
      expect(api.workoutExports.single.syncVersion, 9);
    },
  );

  test(
    'Krafttraining-Export übergibt die geklemmte Pulsreihe (#804)',
    () async {
      final api = _FakeMobilePlatformApi();
      final platform = PigeonNativeFeaturesPlatform(api: api);
      await platform.exportCompletedWorkout(
        CompletedWorkoutHealthExport(
          accountId: 'd8ff16ea-672f-4ac3-a978-2666ee8b0a5f',
          workoutId: '849da1bf-4326-4bfb-b06e-80f994f80044',
          status: 'completed',
          serverVersion: 3,
          startedAtUtc: DateTime.utc(2026, 10, 12, 9),
          completedAtUtc: DateTime.utc(2026, 10, 12, 10),
          heartRate: WorkoutHeartRate(
            heartRateBpm: [0, 98, 300, 148],
            sensorName: 'Polar H10',
          ),
        ),
      );

      final export = api.workoutExports.single;
      expect(export.sampleIntervalSeconds, 5);
      expect(export.heartRateBpm, [0, 98, 0, 148]);
      expect(
        export.startedAtUtcEpochMilliseconds,
        DateTime.utc(2026, 10, 12, 9).millisecondsSinceEpoch,
      );
      expect(
        export.completedAtUtcEpochMilliseconds,
        DateTime.utc(2026, 10, 12, 10).millisecondsSinceEpoch,
      );
    },
  );

  test('Check-in-Port bildet Körperfett und fettfreie Masse ab', () async {
    final api = _FakeMobilePlatformApi()
      ..bodyFatSamples = [
        PlatformBodyCompositionSample(
          measuredAtUtcEpochMilliseconds: 1_791_805_800_000,
          value: 15.2,
          sourceName: 'Waage',
        ),
      ]
      ..leanBodyMassSamples = [
        PlatformBodyCompositionSample(
          measuredAtUtcEpochMilliseconds: 1_791_805_800_000,
          value: 69.1,
          sourceName: 'Gainer',
          syncIdentifier: 'gainer-checkin-a-2026-10-12-leanmass',
        ),
      ];
    final platform = PigeonNativeFeaturesPlatform(api: api);
    final from = DateTime.utc(2026, 10, 12);
    final to = DateTime.utc(2026, 10, 13);

    final fat = await platform.readBodyFatPercentSamples(
      fromUtc: from,
      toUtc: to,
    );
    final lean = await platform.readLeanBodyMassSamples(
      fromUtc: from,
      toUtc: to,
    );

    expect(fat.single.value, 15.2);
    expect(fat.single.measuredAtUtc.isUtc, isTrue);
    expect(lean.single.value, 69.1);
    expect(fat.single.isFromGainer, isFalse);
    expect(lean.single.isFromGainer, isTrue);
  });

  test('Check-in-Port bildet Schritte, Schlaf und Sync-ID ab', () async {
    final api = _FakeMobilePlatformApi()
      ..bodyMassSamples = [
        PlatformBodyMassSample(
          uuid: 'own',
          measuredAtUtcEpochMilliseconds: 1_791_805_800_000,
          weightKilograms: 80.9,
          sourceName: 'Gainer',
          syncIdentifier: 'gainer-checkin-a-2026-10-12-weight',
        ),
        PlatformBodyMassSample(
          uuid: 'foreign',
          measuredAtUtcEpochMilliseconds: 1_791_805_800_000,
          weightKilograms: 81.4,
          sourceName: 'Waage',
        ),
      ]
      ..sleepWindow = PlatformSleepWindow(
        bedtimeUtcEpochMilliseconds: 1_791_760_000_000,
        wakeUtcEpochMilliseconds: 1_791_787_500_000,
        asleepMinutes: 450,
        sourceName: 'Watch',
        fromGainer: false,
      );
    final platform = PigeonNativeFeaturesPlatform(api: api);

    expect(
      await platform.readStepCount(
        fromUtc: DateTime.utc(2026, 10, 12),
        toUtc: DateTime.utc(2026, 10, 13),
      ),
      8432,
    );
    expect(api.stepRanges.single, (
      DateTime.utc(2026, 10, 12).millisecondsSinceEpoch,
      DateTime.utc(2026, 10, 13).millisecondsSinceEpoch,
    ));
    api.stepCount = null;
    expect(
      await platform.readStepCount(
        fromUtc: DateTime.utc(2026, 10, 12),
        toUtc: DateTime.utc(2026, 10, 13),
      ),
      isNull,
    );

    final sleep = (await platform.readSleep(
      fromUtc: DateTime.utc(2026, 10, 11, 16),
      toUtc: DateTime.utc(2026, 10, 12, 12),
    ))!;
    expect(sleep.bedtimeUtc.isUtc, isTrue);
    expect(sleep.wakeUtc.difference(sleep.bedtimeUtc).inMinutes, 458);
    expect(sleep.asleepMinutes, 450);
    expect(sleep.sourceName, 'Watch');
    expect(sleep.fromGainer, isFalse);
    api.sleepWindow = null;
    expect(
      await platform.readSleep(
        fromUtc: DateTime.utc(2026, 10, 11, 16),
        toUtc: DateTime.utc(2026, 10, 12, 12),
      ),
      isNull,
    );

    final samples = await platform.readBodyMassSamples(
      fromUtc: DateTime.utc(2026, 10, 12),
      toUtc: DateTime.utc(2026, 10, 13),
    );
    expect(samples.first.isFromGainer, isTrue);
    expect(samples.first.syncIdentifier, startsWith('gainer-checkin-'));
    expect(samples.last.isFromGainer, isFalse);
    expect(samples.last.syncIdentifier, isNull);
  });

  test('Schreib-Port reicht Werte durch und bildet alle Status ab', () async {
    final api = _FakeMobilePlatformApi();
    final platform = PigeonNativeFeaturesPlatform(api: api);
    final status = {
      PlatformHealthWriteStatus.saved: HealthWriteStatus.saved,
      PlatformHealthWriteStatus.alreadyPresent:
          HealthWriteStatus.alreadyPresent,
      PlatformHealthWriteStatus.notAuthorized: HealthWriteStatus.notAuthorized,
    };
    for (final entry in status.entries) {
      api.writeStatus = entry.key;
      expect(
        await platform.writeBodyMass(
          kilograms: 80.9,
          measuredAtUtc: DateTime.utc(2026, 10, 12, 8),
          syncIdentifier: 'gainer-checkin-a-2026-10-12-weight',
        ),
        entry.value,
      );
      expect(
        await platform.writeSleep(
          bedtimeUtc: DateTime.utc(2026, 10, 11, 21, 30),
          wakeUtc: DateTime.utc(2026, 10, 12, 5),
          syncIdentifier: 'gainer-checkin-a-2026-10-12-sleep',
        ),
        entry.value,
      );
    }
    expect(api.bodyMassWrites.first, (
      80.9,
      DateTime.utc(2026, 10, 12, 8).millisecondsSinceEpoch,
      'gainer-checkin-a-2026-10-12-weight',
    ));
    expect(api.sleepWrites.first, (
      DateTime.utc(2026, 10, 11, 21, 30).millisecondsSinceEpoch,
      DateTime.utc(2026, 10, 12, 5).millisecondsSinceEpoch,
      'gainer-checkin-a-2026-10-12-sleep',
    ));
  });

  test(
    'extension and Live Activity ports send only neutral route/time state',
    () async {
      final api = _FakeMobilePlatformApi();
      final platform = PigeonNativeFeaturesPlatform(api: api);
      final updateAt = DateTime.utc(2026, 10, 12, 10);
      final restEnd = updateAt.add(const Duration(minutes: 2));
      final staleAt = updateAt.add(const Duration(hours: 1));
      final liveState = LiveActivityState(
        sessionId: '849da1bf-4326-4bfb-b06e-80f994f80044',
        timerPhase: RestTimerPhase.running,
        startedAtUtc: updateAt,
        staleAtUtc: staleAt,
        timerTargetAtUtc: restEnd,
        detail: const LiveActivityDetail(
          title: 'Pull',
          exerciseName: 'Latzug',
          setIndex: 1,
          setCount: 3,
        ),
      );
      await platform.publish(
        NeutralExtensionSnapshot(
          schemaVersion: 1,
          generation: 4,
          updatedAtUtc: updateAt,
          availableRoutes: {'training', 'checkIn'},
        ),
      );
      expect(await platform.start(state: liveState), isTrue);
      expect(await platform.update(state: liveState), isTrue);
      await platform.end(liveState.sessionId);
      await platform.endAll();
      await platform.clear(minimumGeneration: 6);

      expect(api.snapshots.single.$1, 1);
      expect(api.snapshots.single.$2, 4);
      expect(api.snapshots.single.$4, ['checkIn', 'training']);
      expect(api.liveActivityCalls.map((call) => call.$1), ['start', 'update']);
      final sent = api.liveActivityCalls.first.$2;
      expect(sent.timerPhase, 'running');
      expect(sent.expired, isFalse);
      expect(
        sent.timerTargetAtUtcEpochMilliseconds,
        restEnd.millisecondsSinceEpoch,
      );
      expect(sent.pausedRemainingSeconds, isNull);
      expect(sent.detail?.exerciseName, 'Latzug');
      expect(sent.detail?.setIndex, 1);
      expect(api.endedActivities, [liveState.sessionId, '*']);
      expect(api.clearedSnapshots, 1);
    },
  );

  test('Bedienzeile und Befehle der Live-Aktivität (#1188)', () async {
    final api = _FakeMobilePlatformApi();
    final platform = PigeonNativeFeaturesPlatform(api: api);
    final changedAt = DateTime.utc(2026, 12, 25, 18);
    LiveActivityState state(LiveSetControls controls) => LiveActivityState(
      sessionId: '849da1bf-4326-4bfb-b06e-80f994f80044',
      timerPhase: RestTimerPhase.ready,
      startedAtUtc: changedAt,
      staleAtUtc: changedAt.add(const Duration(hours: 1)),
      detail: LiveActivityDetail(
        title: 'Beine',
        exerciseName: 'Farmer’s Walk',
        setIndex: 2,
        setCount: 3,
        exercise: (index: 1, count: 4),
        controls: controls,
      ),
    );

    await platform.start(
      state: state(
        LiveSetEntry(
          setId: 'set-2',
          input: WatchSetInput(
            exerciseKind: ExerciseKind.carry,
            weightUnit: WeightUnit.lbs,
            weightKg: 32,
            measured: (durationSeconds: 30, distanceMeters: 40),
            valuesChangedAtUtc: changedAt,
          ),
        ),
      ),
    );
    await platform.update(state: state(const LiveSetsDone()));

    final open = api.liveActivityCalls.first.$2.detail!;
    expect((open.exerciseIndex, open.exerciseCount), (1, 4));
    expect(open.setId, 'set-2');
    expect(open.allSetsDone, isFalse);
    expect(open.setInput!.exerciseKind, 'carry');
    expect(open.setInput!.weightUnit, 'lbs');
    expect(open.setInput!.weightKg, 32);
    expect(open.setInput!.durationSeconds, 30);
    expect(open.setInput!.distanceMeters, 40);
    expect(
      open.setInput!.valuesChangedAtUtcEpochMilliseconds,
      changedAt.millisecondsSinceEpoch,
    );
    final done = api.liveActivityCalls.last.$2.detail!;
    expect((done.setId, done.setInput, done.allSetsDone), (null, null, true));

    api.liveSetCommands = [
      PlatformLiveSetCommand(
        id: 'c1',
        sessionId: 'workout',
        setId: 'set-2',
        weightKg: 34.5,
        distanceMeters: 45,
        editedAtUtcEpochMilliseconds: changedAt.millisecondsSinceEpoch,
        expiresAtUtcEpochMilliseconds: changedAt.millisecondsSinceEpoch + 8000,
      ),
    ];
    final command = (await platform.liveSets.takeCommands()).single;
    expect(
      (command.id, command.workoutId, command.setId),
      ('c1', 'workout', 'set-2'),
    );
    expect(command.values.weightKg, 34.5);
    expect(command.values.distanceMeters, 45);
    expect(command.values.repetitions, isNull);
    expect(command.values.editedAtUtc, changedAt);
    expect(command.expiresAtUtc, changedAt.add(const Duration(seconds: 8)));
    await platform.liveSets.finishCommand('c1', confirmed: false);
    expect(api.finishedLiveSetCommands, [('c1', false)]);
  });

  test('Workout-Sicherung bildet Recht, Anfrage und Löschen ab', () async {
    final api = _FakeMobilePlatformApi();
    final platform = PigeonNativeFeaturesPlatform(api: api);
    for (final (native, port) in [
      (
        PlatformWorkoutWriteAccess.notDetermined,
        HealthWorkoutWriteAccess.notDetermined,
      ),
      (PlatformWorkoutWriteAccess.denied, HealthWorkoutWriteAccess.denied),
      (
        PlatformWorkoutWriteAccess.authorized,
        HealthWorkoutWriteAccess.authorized,
      ),
    ]) {
      api.workoutAccess = native;
      expect(await platform.workoutWriteAccess(), port);
    }
    for (final pending in [true, false]) {
      api.syncAuthorizationPending = pending;
      expect(await platform.workoutSyncAuthorizationPending(), pending);
    }
    expect(
      await platform.deleteExportedWorkout('gainer.cardio.v1.abc'),
      isTrue,
    );
    expect(api.deletedWorkouts, ['gainer.cardio.v1.abc']);
  });

  test('uncompleted workouts cannot be wrapped in a Health export request', () {
    expect(
      () => CompletedWorkoutHealthExport(
        accountId: 'd8ff16ea-672f-4ac3-a978-2666ee8b0a5f',
        workoutId: '849da1bf-4326-4bfb-b06e-80f994f80044',
        status: 'running',
        serverVersion: 1,
        startedAtUtc: DateTime.utc(2026, 10, 12, 9),
        completedAtUtc: DateTime.utc(2026, 10, 12, 10),
      ),
      throwsArgumentError,
    );
  });
}
