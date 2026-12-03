import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/health/daily_activity_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_conflict_recovery.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_protocol.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/health/daily_activity.dart';

const _accountId = '00000000-0000-4000-8000-000000000091';
const _day = '2026-11-29';

void main() {
  test('Protokoll 10 kennt die Tagesaktivität', () {
    expect(nativeSyncProtocolVersion, greaterThanOrEqualTo(10));
    expect(
      SyncPayloadCodec.aggregateTypeForResource('DailyActivityDay'),
      dailyActivityAggregateType,
    );
    expect(forceableAggregateTypes, contains(dailyActivityAggregateType));
    expect(supportsThreeWayMerge(dailyActivityAggregateType), isTrue);
  });

  test('der Serverstand verliert ID und Version', () {
    expect(
      SyncPayloadCodec.normalizeSnapshot('DailyActivityDay', {
        'dailyActivityDayId': 'id',
        'localDate': _day,
        'steps': 8432,
        'activeEnergyKcal': null,
        'createdAtUtc': '2026-11-29T09:00:00Z',
        'updatedAtUtc': '2026-11-29T10:00:00Z',
        'version': 3,
      }),
      {
        'localDate': _day,
        'steps': 8432,
        'activeEnergyKcal': null,
        'createdAtUtc': '2026-11-29T09:00:00Z',
        'updatedAtUtc': '2026-11-29T10:00:00Z',
      },
    );
  });

  group('Payload', () {
    late LocalDatabase database;
    late LocalSyncStore store;
    late DailyActivityRepository repository;
    var next = 300;

    setUp(() {
      database = LocalDatabase(NativeDatabase.memory());
      store = LocalSyncStore(database: database, accountId: _accountId);
      repository = DailyActivityRepository(
        store: store,
        ids: () =>
            '00000000-0000-4000-8000-${(++next).toString().padLeft(12, '0')}',
        clock: () => DateTime.utc(2026, 11, 29, 12),
      );
    });

    tearDown(() => database.close());

    test('setDailyActivity sendet den ganzen Tag mit null-Werten', () async {
      await repository.save(
        DailyActivityDay(localDate: _day, steps: 1234, activeEnergyKcal: null),
      );
      final mutation = (await store.readOutbox()).single;
      final body = mutation.body! as Map<String, dynamic>;
      expect(mutation.operation, LocalMutationOperation.create);
      expect(
        SyncPayloadCodec.serverOperation(mutation, body),
        'setDailyActivity',
      );
      expect(SyncPayloadCodec.serverPayload(mutation, body, 0), {
        'dailyActivityDayId': dailyActivityDayId(_accountId, _day),
        'localDate': _day,
        'baseVersion': 0,
        'steps': 1234,
        'activeEnergyKcal': null,
      });
    });

    test('ein Konflikt nennt den Tag und lässt sich erzwingen', () async {
      await repository.save(
        DailyActivityDay(localDate: _day, steps: 500, activeEnergyKcal: 20),
      );
      final pending = (await store.readOutbox()).single;
      await store.upsertConflict(
        LocalConflictRecord(
          conflictId: pending.mutationId,
          aggregateType: dailyActivityAggregateType,
          aggregateId: pending.aggregateId,
          createdAtUtc: DateTime.utc(2026, 11, 29, 12),
          code: 'stale_base_version',
          detail: const {'baseVersion': 0},
        ),
      );
      final info = (await store
          .readConflictResourceInfos())[pending.mutationId]!;
      expect(info.title, _day);
      expect(info.canForceLocal, isTrue);
    });

    test('andere Konten bilden andere IDs', () {
      expect(
        dailyActivityDayId(_accountId, _day),
        isNot(dailyActivityDayId('00000000-0000-4000-8000-000000000092', _day)),
      );
    });
  });

  group('Drei-Wege-Merge', () {
    Map<String, Object?> day(int? steps, int? energy) => {
      'localDate': _day,
      'steps': steps,
      'activeEnergyKcal': energy,
      'createdAtUtc': '2026-11-29T09:00:00Z',
      'updatedAtUtc': '2026-11-29T10:00:00Z',
    };

    test('je Feld; null bleibt null', () {
      final merged = threeWayMerge(
        base: day(1000, null),
        ours: day(4000, null),
        theirs: day(1000, null),
        aggregateType: dailyActivityAggregateType,
      );
      expect(merged, isNotNull);
      expect(merged!['steps'], 4000);
      expect(merged['activeEnergyKcal'], isNull);
    });

    test('verschiedene Werte beider Seiten sind ein Konflikt', () {
      expect(
        threeWayMerge(
          base: day(1000, null),
          ours: day(4000, null),
          theirs: day(3000, null),
          aggregateType: dailyActivityAggregateType,
        ),
        isNull,
      );
    });

    test('ungültige Stände sind ein Konflikt', () {
      expect(
        threeWayMerge(
          base: day(1000, null),
          ours: day(300000, null),
          theirs: day(1000, null),
          aggregateType: dailyActivityAggregateType,
        ),
        isNull,
      );
    });
  });
}
