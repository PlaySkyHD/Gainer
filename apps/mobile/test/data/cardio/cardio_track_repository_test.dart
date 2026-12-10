import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

const accountId = '00000000-0000-4000-8000-000000000001';
String testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Synthetische Strecke am Nullpunkt (keine echten Orte): je Sekunde etwa
/// 10 m nach Norden.
GpsTrack syntheticTrack(int points) => GpsTrack([
  for (var i = 0; i < points; i++)
    GpsTrackPoint(
      offsetMs: i * 1000,
      latitudeE6: i * 90,
      longitudeE6: 0,
      altitudeDm: 100 + i,
    ),
]);

CardioSession trackSession(String id) => CardioSession(
  sessionId: id,
  activityType: CardioActivityType.running,
  startedAtUtc: DateTime.utc(2026, 10, 18, 10),
  endedAtUtc: DateTime.utc(2026, 10, 18, 10, 1),
  heartRateBpm: List.filled(12, 130),
  rrIntervalsMs: const [],
  distanceKm: 0.05,
  trackStats: CardioTrackStats(elevationGainM: 1, elevationLossM: 0),
  createdAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
);

class _FakeRemote implements CardioTrackRemote {
  final uploads = <String>[];
  final server = <String, GpsTrack>{};
  Object? uploadError;
  Object? downloadError;
  var downloads = 0;

  @override
  Future<void> upload(String sessionId, GpsTrack track) async {
    uploads.add(sessionId);
    if (uploadError case final error?) throw error;
    server[sessionId] = track;
  }

  @override
  Future<GpsTrack?> download(String sessionId) async {
    downloads++;
    if (downloadError case final error?) throw error;
    return server[sessionId];
  }
}

void main() {
  // Der Upgrade-Test öffnet eine zweite Datenbank auf einer Datei.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalDatabase database;
  late LocalSyncStore store;
  late _FakeRemote remote;
  late CardioRepository repository;
  var nextId = 100;
  var now = DateTime.utc(2026, 10, 18, 10, 2);

  CardioRepository open() => CardioRepository(
    store: store,
    ids: () => testId(nextId++),
    clock: () => now,
    trackRemote: remote,
  );

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: accountId);
    remote = _FakeRemote();
    nextId = 100;
    now = DateTime.utc(2026, 10, 18, 10, 2);
    repository = open();
  });

  tearDown(() async {
    repository.tracks.dispose();
    await database.close();
  });

  /// Wie ein erfolgreicher Push: Der Server bestätigt die Einheit.
  Future<void> confirm(String id, {int version = 1}) async {
    final row = await store.readAggregate(cardioSessionAggregateType, id);
    await (database.update(database.localResources)..where(
          (t) =>
              t.aggregateType.equals(cardioSessionAggregateType) &
              t.aggregateId.equals(id),
        ))
        .write(
          LocalResourcesCompanion(
            envelopeJson: Value(
              LocalAggregateEnvelope<Object?>(
                aggregateId: id,
                serverSnapshot: row!.workingCopy,
                workingCopy: row.workingCopy,
                serverVersion: version,
                optimisticVersion: version,
                syncState: LocalSyncState.clean,
              ).encode(),
            ),
          ),
        );
  }

  Future<LocalCardioTrack?> row(String id) => (database.select(
    database.localCardioTracks,
  )..where((t) => t.sessionId.equals(id))).getSingleOrNull();

  Future<String> saveWithTrack([int points = 6]) async {
    final id = repository.newSessionId();
    await repository.saveFinished(
      trackSession(id),
      track: syntheticTrack(points),
    );
    return id;
  }

  group('saving', () {
    test('stores session and track together as pending', () async {
      final id = await saveWithTrack();
      final session = await repository.readSession(id);
      expect(session?.trackRecorded, isTrue);
      expect(session?.elevationGainM, 1);
      expect(await repository.tracks.readLocal(id), isNotNull);
      expect(
        (await repository.tracks.readLocal(id))!.points,
        syntheticTrack(6).points,
      );
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.pending,
      );
      expect(await store.readOutbox(), hasLength(1));
    });

    test('rejects a track for a session without trackRecorded', () async {
      final id = repository.newSessionId();
      final plain = CardioSession(
        sessionId: id,
        startedAtUtc: DateTime.utc(2026, 10, 18, 10),
        endedAtUtc: DateTime.utc(2026, 10, 18, 10, 1),
        heartRateBpm: const [],
        rrIntervalsMs: const [],
        createdAtUtc: DateTime.utc(2026),
        updatedAtUtc: DateTime.utc(2026),
      );
      await expectLater(
        repository.saveFinished(plain, track: syntheticTrack(3)),
        throwsArgumentError,
      );
      await expectLater(
        repository.saveFinished(trackSession(id), track: GpsTrack(const [])),
        throwsArgumentError,
      );
      expect(await repository.hasSession(id), isFalse);
      expect(await row(id), isNull);
    });

    test(
      'a failing track write leaves no session and no outbox entry',
      () async {
        await database.customStatement('DROP TABLE cardio_tracks');
        final id = repository.newSessionId();
        await expectLater(
          repository.saveFinished(trackSession(id), track: syntheticTrack(3)),
          throwsA(anything),
        );
        expect(await repository.hasSession(id), isFalse);
        expect(await store.readOutbox(), isEmpty);
      },
    );

    test('deleting the session deletes its track', () async {
      final id = await saveWithTrack();
      await repository.deleteSession(id);
      expect(await row(id), isNull);
    });

    test('details keep the GPS distance of a session with track', () async {
      final id = await saveWithTrack();
      final updated = await repository.updateDetails(id, distanceKm: 12);
      expect(updated.distanceKm, 0.05);
      expect(updated.trackRecorded, isTrue);
    });
  });

  group('upload queue', () {
    test('waits for the server, then uploads once', () async {
      final id = await saveWithTrack();
      await repository.tracks.uploadPending();
      expect(remote.uploads, isEmpty);
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.pending,
      );

      await confirm(id);
      await repository.tracks.uploadPending();
      expect(remote.uploads, [id]);
      expect(remote.server[id]!.points, syntheticTrack(6).points);
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.uploaded,
      );

      await repository.tracks.uploadPending();
      expect(remote.uploads, [id]);
    });

    test('409 ends the upload', () async {
      final id = await saveWithTrack();
      await confirm(id);
      remote.uploadError = const ApiException(
        statusCode: 409,
        code: 'conflict',
        message: 'Track exists.',
      );
      await repository.tracks.uploadPending();
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.uploaded,
      );
      expect((await row(id))!.uploadAttempts, 0);
    });

    test('409 account_changed keeps the track waiting', () async {
      final id = await saveWithTrack();
      await confirm(id);
      remote.uploadError = const ApiException(
        statusCode: 409,
        code: 'account_changed',
        message: 'Account changed.',
      );
      await repository.tracks.uploadPending();
      // Die Strecke liegt nicht auf dem Server; sie darf nicht als
      // hochgeladen gelten.
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.pending,
      );
      expect((await row(id))!.uploadAttempts, 1);
    });

    test('400 ends the upload as rejected; 404 waits with backoff', () async {
      final id = await saveWithTrack();
      await confirm(id);
      remote.uploadError = const ApiException(
        statusCode: 404,
        code: 'not_found',
        message: 'Unknown session.',
      );
      await repository.tracks.uploadPending();
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.pending,
      );
      expect((await row(id))!.uploadAttempts, 1);

      now = now.add(const Duration(seconds: 30));
      remote.uploadError = const ApiException(
        statusCode: 400,
        code: 'validation_failed',
        message: 'The session has no GPS track.',
      );
      await repository.tracks.uploadPending();
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.rejected,
      );
      expect((await row(id))!.nextUploadAtEpochMs, isNull);
      expect(remote.uploads, hasLength(2));

      // Kein weiterer Versuch, auch nicht nach langer Zeit; lokal bleibt sie.
      now = now.add(const Duration(days: 1));
      remote.uploadError = null;
      await repository.tracks.uploadPending();
      expect(remote.uploads, hasLength(2));
      expect(await repository.tracks.readLocal(id), isNotNull);
    });

    test('network errors and 5xx back off from 30 s, doubling', () async {
      final id = await saveWithTrack();
      await confirm(id);
      remote.uploadError = const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
      await repository.tracks.uploadPending();
      var stored = (await row(id))!;
      expect(stored.uploadState, 'pending');
      expect(stored.uploadAttempts, 1);
      expect(
        stored.nextUploadAtEpochMs,
        now.add(const Duration(seconds: 30)).millisecondsSinceEpoch,
      );

      // Noch nicht fällig: kein neuer Versuch.
      await repository.tracks.uploadPending();
      expect(remote.uploads, hasLength(1));

      now = now.add(const Duration(seconds: 30));
      remote.uploadError = const ApiException(
        statusCode: 503,
        code: 'unavailable',
        message: 'later',
      );
      await repository.tracks.uploadPending();
      stored = (await row(id))!;
      expect(remote.uploads, hasLength(2));
      expect(stored.uploadAttempts, 2);
      expect(
        stored.nextUploadAtEpochMs,
        now.add(const Duration(seconds: 60)).millisecondsSinceEpoch,
      );

      now = now.add(const Duration(seconds: 60));
      remote.uploadError = null;
      await repository.tracks.uploadPending();
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.uploaded,
      );
    });

    test('backoff tops out at one hour', () {
      expect(CardioTrackRepository.retryDelay(1), const Duration(seconds: 30));
      expect(CardioTrackRepository.retryDelay(2), const Duration(seconds: 60));
      expect(
        CardioTrackRepository.retryDelay(7),
        const Duration(seconds: 1920),
      );
      expect(CardioTrackRepository.retryDelay(8), const Duration(hours: 1));
      expect(CardioTrackRepository.retryDelay(100), const Duration(hours: 1));
    });

    test('the queue survives a restart', () async {
      final id = await saveWithTrack();
      await confirm(id);
      repository.tracks.dispose();
      // Neue Instanz auf derselben Datenbank, wie nach einem Neustart.
      repository = open();
      await repository.tracks.uploadPending();
      expect(remote.uploads, [id]);
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.uploaded,
      );
    });

    test('tracks of sessions removed by a pull disappear', () async {
      final id = await saveWithTrack();
      await (database.delete(
        database.localResources,
      )..where((t) => t.aggregateId.equals(id))).go();
      await repository.tracks.uploadPending();
      expect(await row(id), isNull);
      expect(remote.uploads, isEmpty);
    });
  });

  group('load', () {
    Future<String> saveWithoutLocalTrack() async {
      final id = repository.newSessionId();
      await repository.saveFinished(trackSession(id));
      return id;
    }

    test('downloads a missing track once and keeps it as uploaded', () async {
      final id = await saveWithoutLocalTrack();
      remote.server[id] = syntheticTrack(4);
      final loaded = await repository.tracks.load(id);
      expect(loaded?.points, syntheticTrack(4).points);
      expect(
        await repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.uploaded,
      );
      await repository.tracks.load(id);
      expect(remote.downloads, 1);
    });

    test('404 or a network error means unavailable', () async {
      final id = await saveWithoutLocalTrack();
      expect(await repository.tracks.load(id), isNull);
      remote.downloadError = const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
      expect(await repository.tracks.load(id), isNull);
      expect(await row(id), isNull);
    });

    test('prefers the local track', () async {
      final id = await saveWithTrack(3);
      remote.server[id] = syntheticTrack(9);
      expect((await repository.tracks.load(id))?.length, 3);
      expect(remote.downloads, 0);
    });
  });

  test('upgrade from schema 5 creates cardio_tracks', () async {
    final directory = await Directory.systemTemp.createTemp('gainer-track-');
    try {
      final file = File('${directory.path}/account.sqlite');
      final before = LocalDatabase(NativeDatabase(file));
      await before.customSelect('SELECT 1').get();
      await before.customStatement('DROP TABLE cardio_tracks');
      await before.close();
      final legacy = sqlite.sqlite3.open(file.path);
      legacy.execute('PRAGMA user_version = 5');
      legacy.close();

      final upgraded = LocalDatabase(NativeDatabase(file));
      final upgradedStore = LocalSyncStore(
        database: upgraded,
        accountId: accountId,
      );
      final tracks = CardioTrackRepository(store: upgradedStore);
      expect(await tracks.readLocal(testId(1)), isNull);
      await upgraded.close();
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
