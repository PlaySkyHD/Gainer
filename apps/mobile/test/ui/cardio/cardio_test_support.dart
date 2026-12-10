import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/strava/strava_service.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/repositories/training/unit_energy_people.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/gps_track_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_feature.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';

import '../../support/personal_data_support.dart';

export '../../support/unit_energy_support.dart';

const accountId = '00000000-0000-4000-8000-000000000001';

String testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Speichert die Einheit wie schon gesendet (kein wartender Eintrag) und
/// löscht sie danach. Es bleibt eine gelöschte Einheit im Speicher; ohne das
/// Senden fasst die Outbox Anlegen und Löschen zu nichts zusammen.
Future<void> saveSyncedThenDelete(
  CardioRepository repository,
  CardioSession session,
) async {
  await repository.saveFinished(session);
  for (final mutation in await repository.store.readOutbox(
    aggregateType: cardioSessionAggregateType,
  )) {
    await repository.store.deleteMutation(mutation.mutationId);
  }
  await repository.deleteSession(session.sessionId);
}

class FakeHeartRate implements HeartRatePlatform {
  HeartRateMonitoringConfig? monitoring;
  final started = <HeartRateMonitoringConfig>[];
  final updated = <HeartRateMonitoringConfig>[];
  final stopped = <String>[];
  final connected = <String>[];
  final samples = <CardioSample>[];
  var scans = 0;
  var disconnects = 0;
  BluetoothProblem? problem;
  bool hasSensor = true;

  /// Gemerkte Pulsquelle; `apple-watch` wie die Uhr.
  String sensorId = 'sensor-1';
  String sensorName = 'Polar H10';
  HeartRateConnectionState connection = HeartRateConnectionState.connected;
  int? latestBpm;
  DateTime? latestAt;

  /// Jüngster Stand von Energie und Distanz der Uhr (#831).
  WatchMetricsReading? watchMetrics;

  /// Zustand der Live Activity, solange eine Überwachung mit Live Activity läuft.
  CardioLiveActivityState liveActivity = CardioLiveActivityState.running;

  /// Hält `readStatus` an, bis der Test ihn abschließt.
  Completer<void>? statusGate;
  var statusReads = 0;

  @override
  Future<HeartRateStatus> readStatus(int afterSequence) async {
    statusReads++;
    final gate = statusGate;
    if (gate != null) await gate.future;
    if (problem != null) throw BluetoothUnavailableException(problem!);
    return HeartRateStatus(
      bluetoothState: HeartRateBluetoothState.poweredOn,
      connectionState: connection,
      sensorId: hasSensor ? sensorId : null,
      sensorName: hasSensor ? sensorName : null,
      batteryPercent: 80,
      latestBpm: latestBpm,
      latestAtUtc: latestAt,
      monitoringSessionId: monitoring?.sessionId,
      liveActivityState: monitoring?.liveActivityEnabled == true
          ? liveActivity
          : null,
      lastSequence: samples.isEmpty ? 0 : samples.last.sequence,
      samples: [
        for (final sample in samples)
          if (sample.sequence > afterSequence) sample,
      ],
      watchMetrics: watchMetrics,
    );
  }

  @override
  Future<List<HeartRateSensor>> scan(Duration duration) async {
    if (problem != null) throw BluetoothUnavailableException(problem!);
    scans++;
    return const [
      HeartRateSensor(id: 'sensor-1', name: 'Polar H10', isConnected: false),
    ];
  }

  @override
  Future<bool> connect(String sensorId) async {
    if (problem != null) throw BluetoothUnavailableException(problem!);
    connected.add(sensorId);
    return true;
  }

  @override
  Future<void> disconnect() async => disconnects++;

  @override
  Future<void> startMonitoring(HeartRateMonitoringConfig config) async {
    monitoring = config;
    started.add(config);
  }

  @override
  Future<void> updateMonitoring(HeartRateMonitoringConfig config) async {
    monitoring = config;
    updated.add(config);
  }

  @override
  Future<void> stopMonitoring(String sessionId) async {
    stopped.add(sessionId);
    monitoring = null;
  }
}

class FakeNotifications implements TimerNotificationPlatform {
  var requests = 0;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return true;
  }

  @override
  Future<void> schedule({
    required String workoutId,
    required int generation,
    required DateTime targetAtUtc,
    required String soundId,
  }) async {}

  @override
  Future<void> cancel(String workoutId) async {}
}

class FakeCardioHealth
    implements CardioHealthPlatform, HealthAuthorizationPlatform {
  var exports = 0;
  Object? failure;

  /// Wirft beim Schreiben selbst (auch ohne Berechtigungsanfrage), wenn gesetzt.
  Object? exportFailure;

  /// Hält den Export an, bis das Future abgeschlossen ist.
  Future<void>? exportGate;

  @override
  Future<bool> isAvailable() async => true;

  /// Wie vor der gemeinsamen Anfrage fragt jeder Export von Hand.
  @override
  Future<bool> healthAuthorizationPending() async => true;

  @override
  Future<void> requestHealthAuthorization() async {
    if (failure != null) throw failure!;
  }

  /// Strecke des letzten Exports (#823).
  GpsTrack? lastRoute;

  /// Ob Apple Health die Route annimmt (Freigabe für Routen); ohne Strecke
  /// gibt es kein Ergebnis.
  bool routeAuthorized = true;

  @override
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export, {
    GpsTrack? route,
  }) async {
    await exportGate;
    if (exportFailure case final error?) throw error;
    exports++;
    lastRoute = route;
    return WorkoutExportReceipt(
      status: HealthExportStatus.saved,
      syncIdentifier: 'gainer.cardio.${export.accountId}.${export.sessionId}',
      syncVersion: export.syncVersion,
      routeSaved: route == null ? null : routeAuthorized,
    );
  }
}

/// GPS-Recorder für Tests (#823): Freigabe, Punkte und letzter Ort sind
/// steuerbar. Punkte nur synthetisch (am Nullpunkt), nie echte Orte.
class FakeGps implements GpsTrackPlatform {
  /// Stand der Freigabe ohne Dialog.
  LocationAuthorization authorization = LocationAuthorization.whenInUse;

  /// Ergebnis des Dialogs, wenn [authorization] noch `notDetermined` ist.
  LocationAuthorization requestResult = LocationAuthorization.whenInUse;
  var permissionRequests = 0;

  /// Einheit, die gerade aufzeichnet (wie `PlatformGpsTrackStatus`).
  String? recordingSessionId;
  bool paused = false;

  /// Nativer Puffer.
  final points = <GpsTrackPoint>[];
  GpsLocationFix? location;

  /// Aufrufe in Reihenfolge, z. B. `start(paused: false)`, `pause`, `stop`.
  final calls = <String>[];
  final announcements = <String>[];
  var reads = 0;

  /// Wirft beim nächsten Lesen, wenn gesetzt.
  Object? readFailure;

  /// Hängt einen Punkt [meters] Meter nördlich des Nullpunkts an
  /// ([offset] ab Start der Einheit).
  void addPoint(Duration offset, double meters, {int? altitudeDm}) =>
      points.add(
        GpsTrackPoint(
          offsetMs: offset.inMilliseconds,
          // 1° Breite ≈ 111.195 m (Haversine mit Erdradius 6.371 km).
          latitudeE6: (meters / 111195 * 1e6).round(),
          longitudeE6: 0,
          altitudeDm: altitudeDm,
        ),
      );

  @override
  Future<LocationAuthorization> requestLocationPermission() async {
    permissionRequests++;
    if (authorization == LocationAuthorization.notDetermined) {
      authorization = requestResult;
    }
    return authorization;
  }

  @override
  Future<LocationAuthorization> locationAuthorization() async => authorization;

  @override
  Future<void> startGpsTrack({
    required String sessionId,
    required CardioActivityType activityType,
    required DateTime startedAtUtc,
    required bool paused,
  }) async {
    calls.add('start(paused: $paused)');
    recordingSessionId = sessionId;
    this.paused = paused;
  }

  @override
  Future<void> pauseGpsTrack(String sessionId) async {
    calls.add('pause');
    paused = true;
  }

  @override
  Future<void> resumeGpsTrack(String sessionId) async {
    calls.add('resume');
    paused = false;
  }

  @override
  Future<void> stopGpsTrack(String sessionId) async {
    calls.add('stop');
    if (recordingSessionId == sessionId) recordingSessionId = null;
  }

  @override
  Future<void> discardGpsTrack(String sessionId) async {
    calls.add('discard');
    points.clear();
  }

  @override
  Future<GpsTrackStatus> readGpsTrack(String sessionId, int fromIndex) async {
    reads++;
    if (readFailure case final error?) {
      readFailure = null;
      throw error;
    }
    final from = fromIndex.clamp(0, points.length);
    return GpsTrackStatus(
      sessionId: recordingSessionId,
      authorization: authorization,
      paused: paused,
      pointCount: points.length,
      fromIndex: from,
      points: points.sublist(from),
      location: location,
    );
  }

  @override
  Future<void> speakCardioAnnouncement(String text) async =>
      announcements.add(text);
}

/// Cardio-Repository, dessen Entwurf-Löschen der Test scheitern lassen kann.
class FlakyCardioRepository extends CardioRepository {
  FlakyCardioRepository({
    required super.store,
    super.ids,
    super.clock,
    super.personalData,
    super.energyPeople,
    super.trackRemote,
  });

  /// So oft scheitert `clearDraft` noch.
  var clearDraftFailures = 0;

  @override
  Future<void> clearDraft() async {
    if (clearDraftFailures > 0) {
      clearDraftFailures--;
      throw StateError('Speicher nicht verfügbar.');
    }
    return super.clearDraft();
  }

  /// So oft scheitert `writeDraft` noch.
  var writeDraftFailures = 0;

  @override
  Future<void> writeDraft(CardioDraft draft) async {
    if (writeDraftFailures > 0) {
      writeDraftFailures--;
      throw StateError('Speicher nicht verfügbar.');
    }
    return super.writeDraft(draft);
  }

  /// So oft scheitert `updateDetails` noch.
  var updateDetailsFailures = 0;

  @override
  Future<CardioSession> updateDetails(
    String id, {
    double? distanceKm,
    double? averagePowerWatts,
    double? energyKcal,
    String? notes,
  }) async {
    if (updateDetailsFailures > 0) {
      updateDetailsFailures--;
      throw StateError('Speicher nicht verfügbar.');
    }
    return super.updateDetails(
      id,
      distanceKm: distanceKm,
      averagePowerWatts: averagePowerWatts,
      energyKcal: energyKcal,
      notes: notes,
    );
  }
}

/// In-Memory-Datenbank mit Cardio-Repository, Fake-Gurt und steuerbarer Uhr.
class CardioHarness {
  CardioHarness._(
    this.database,
    this.store,
    this.repository,
    this.platform,
    this.health,
    this.controller,
    this._clock,
    this.personalData,
  );

  final LocalDatabase database;
  final LocalSyncStore store;
  final FlakyCardioRepository repository;

  /// „Persönliche Daten“, wenn mit `personalData: true` angelegt.
  final PersonalData? personalData;
  final FakeHeartRate platform;
  final FakeCardioHealth health;
  final CardioSessionController controller;
  final _Clock _clock;

  /// Strava des Kontos; null wie offline.
  StravaService? strava;

  DateTime get now => _clock.value;

  set now(DateTime value) => _clock.value = value;

  /// Eine Instanz je Konto wie in der App: Detailansicht und automatisches
  /// Sichern teilen ihr Änderungssignal.
  late final CardioHealthExporter healthExporter = CardioHealthExporter(
    store: store,
    repository: repository,
    platform: health,
    authorization: HealthAuthorization(platform: health),
  );

  CardioFeature get feature => CardioFeature(
    repository: repository,
    session: controller,
    health: healthExporter,
    strava: strava,
  );

  /// Mit [personalData] kommen Puls und Alter aus „Persönliche Daten“ wie in
  /// der App; ohne gelten nur die alten, lokal gespeicherten Werte.
  static Future<CardioHarness> create({
    DateTime? now,
    bool personalData = false,
    WatchPlatform? watch,
    UnitEnergyPersonSource? energyPeople,
    LocalSyncStore Function(LocalDatabase database)? storeFor,
  }) async {
    final database = LocalDatabase(NativeDatabase.memory());
    final store =
        storeFor?.call(database) ??
        LocalSyncStore(database: database, accountId: accountId);
    final clock = _Clock(now ?? DateTime.utc(2026, 10, 18, 10));
    var id = 100;
    final personal = personalData
        ? personalDataFor(store, now: clock.value)
        : null;
    final repository = FlakyCardioRepository(
      store: store,
      ids: () => testId(id++),
      clock: () => clock.value,
      personalData: personal,
      energyPeople: energyPeople,
    );
    final platform = FakeHeartRate();
    final controller = CardioSessionController(
      repository: repository,
      platform: platform,
      notifications: FakeNotifications(),
      trainingPreferences: TrainingPreferences(store: store),
      autoPoll: false,
      clock: () => clock.value,
      watchPlatform: watch,
    );
    return CardioHarness._(
      database,
      store,
      repository,
      platform,
      FakeCardioHealth(),
      controller,
      clock,
      personal,
    );
  }

  /// Legt eine beendete Einheit an.
  Future<CardioSession> seedSession({
    required DateTime start,
    Duration length = const Duration(minutes: 30),
    List<int>? heartRate,
    CardioTargetZone? zone = const CardioTargetZone(lowBpm: 120, highBpm: 140),
    List<int> rr = const [],
    CardioActivityType activityType = CardioActivityType.indoorCycling,
    List<CardioPause> pauses = const [],
  }) {
    final samples =
        heartRate ??
        [for (var i = 0; i < length.inSeconds ~/ 5 + 1; i++) 125 + (i % 20)];
    now = start.add(length);
    return repository.saveFinished(
      CardioSession(
        sessionId: repository.newSessionId(),
        activityType: activityType,
        startedAtUtc: start,
        endedAtUtc: start.add(length),
        targetZone: zone,
        heartRateBpm: samples,
        rrIntervalsMs: rr,
        pauses: pauses,
        sensorName: 'Polar H10',
        createdAtUtc: start.add(length),
        updatedAtUtc: start.add(length),
      ),
    );
  }

  Future<void> dispose() async {
    controller.dispose();
    await personalData?.dispose();
    await database.close();
  }
}

class _Clock {
  _Clock(this.value);
  DateTime value;
}

/// Lässt echte Datenbankantworten eintreffen und pumpt dabei Frames. Kein
/// `pumpAndSettle`: laufende Timer der Cardio-Ansichten melden sich jede Sekunde.
Future<void> pumpUi(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Schaltfläche in einem geöffneten gestapelten Dialog.
Finder inDialog(String label) => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is GainerStackedDialog),
  matching: find.text(label),
);

/// Telefon-Größe für Layouts.
void phoneSize(WidgetTester tester, {double height = 844}) {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Test-App wie `trainingTestApp`, aber mit wählbarer Farbwelt (R5 H.1
/// Punkt 4: Cardio wird in Graphit und in Mitternacht dunkel geprüft).
Widget cardioWorldApp({
  required Widget home,
  GainerColorWorld world = GainerColorWorlds.standard,
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) => CupertinoApp(
  debugShowCheckedModeBanner: false,
  theme: GainerTheme.forWorld(world, brightness),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      platformBrightness: brightness,
      textScaler: TextScaler.linear(textScale),
    ),
    child: GainerDesign(colorWorld: world, child: child!),
  ),
  home: home,
);
