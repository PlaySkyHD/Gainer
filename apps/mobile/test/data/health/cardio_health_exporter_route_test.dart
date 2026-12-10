import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';

import '../../support/fake_health_platform.dart';

const accountId = '00000000-0000-4000-8000-000000000001';
String testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Synthetische Strecke am Nullpunkt (keine echten Orte).
GpsTrack syntheticTrack(int points) => GpsTrack([
  for (var i = 0; i < points; i++)
    GpsTrackPoint(offsetMs: i * 1000, latitudeE6: i * 90, longitudeE6: 0),
]);

final endedAt = DateTime.utc(2026, 10, 18, 10, 30);

CardioSession session(String id, {bool withTrack = true}) => CardioSession(
  sessionId: id,
  activityType: CardioActivityType.running,
  startedAtUtc: DateTime.utc(2026, 10, 18, 10),
  endedAtUtc: endedAt,
  heartRateBpm: List.filled(12, 130),
  rrIntervalsMs: const [],
  distanceKm: 0.05,
  trackStats: withTrack ? CardioTrackStats() : null,
  createdAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
);

class _FakeHealth implements CardioHealthPlatform {
  final routes = <GpsTrack?>[];
  bool routeSaved = true;

  @override
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export, {
    GpsTrack? route,
  }) async {
    routes.add(route);
    return WorkoutExportReceipt(
      status: HealthExportStatus.saved,
      syncIdentifier: 'gainer.cardio.${export.sessionId}',
      syncVersion: export.syncVersion,
      routeSaved: route == null ? null : routeSaved,
    );
  }
}

class _FakeRemote implements CardioTrackRemote {
  final server = <String, GpsTrack>{};

  @override
  Future<void> upload(String sessionId, GpsTrack track) async {}

  @override
  Future<GpsTrack?> download(String sessionId) async => server[sessionId];
}

void main() {
  late LocalDatabase database;
  late CardioRepository repository;
  late _FakeHealth health;
  late _FakeRemote remote;
  late CardioHealthExporter exporter;
  var nextId = 100;
  var now = endedAt;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    final store = LocalSyncStore(database: database, accountId: accountId);
    nextId = 100;
    now = endedAt.add(const Duration(minutes: 1));
    remote = _FakeRemote();
    repository = CardioRepository(
      store: store,
      ids: () => testId(nextId++),
      clock: () => now,
      trackRemote: remote,
    );
    health = _FakeHealth();
    exporter = CardioHealthExporter(
      store: store,
      repository: repository,
      platform: health,
      authorization: HealthAuthorization(platform: FakeHealthPlatform()),
      clock: () => now,
    );
  });

  tearDown(() async {
    repository.tracks.dispose();
    await database.close();
  });

  test('exports the local route and remembers that it was saved', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(session(id), track: syntheticTrack(5));

    await exporter.export(id);
    expect(health.routes.single?.points, syntheticTrack(5).points);
    final state = await exporter.exportState(id);
    expect(state.exported, isTrue);
    expect(state.routeSaved, isTrue);
  });

  test('without route permission the state says without route', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(session(id), track: syntheticTrack(5));
    health.routeSaved = false;

    await exporter.export(id);
    expect((await exporter.exportState(id)).routeSaved, isFalse);
  });

  test('loads a missing route from the server', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(session(id));
    remote.server[id] = syntheticTrack(3);

    await exporter.export(id);
    expect(health.routes.single?.length, 3);
  });

  test('a missing route fails the export and it is retried', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(session(id));

    await expectLater(exporter.export(id), throwsStateError);
    expect(health.routes, isEmpty);
    final failed = await exporter.exportState(id);
    expect(failed.exported, isFalse);
    expect(failed.failed, isTrue);

    remote.server[id] = syntheticTrack(4);
    await exporter.export(id);
    expect(health.routes.single?.length, 4);
    expect((await exporter.exportState(id)).routeSaved, isTrue);
  });

  test('seven days after the end it exports without route', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(session(id));
    now = endedAt.add(CardioHealthExporter.routeWait);

    await exporter.export(id);
    expect(health.routes, [null]);
    final state = await exporter.exportState(id);
    expect(state.exported, isTrue);
    expect(state.routeSaved, isNull);
  });

  test('sessions without track export as before', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(session(id, withTrack: false));

    await exporter.export(id);
    expect(health.routes, [null]);
    expect((await exporter.exportState(id)).routeSaved, isNull);
  });
}
