import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/daily_recovery_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/day_adoption.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/health/daily_recovery.dart';

const _accountId = '00000000-0000-4000-8000-000000000091';
const _day = '2026-12-03';
const _serverId = '00000000-0000-8000-8000-0000000000ff';

Map<String, dynamic> _values({int? sleep, int? rate, int? hrv}) => {
  'localDate': _day,
  'sleepMinutes': sleep,
  'restingHeartRateBpm': rate,
  'hrvSdnnMs': hrv,
  'createdAtUtc': '2026-12-03T06:00:00Z',
  'updatedAtUtc': '2026-12-03T06:00:00Z',
};

void main() {
  group('Outbox', () {
    late LocalDatabase database;
    late LocalSyncStore store;
    late DailyRecoveryRepository repository;
    var next = 300;

    setUp(() {
      database = LocalDatabase(NativeDatabase.memory());
      store = LocalSyncStore(database: database, accountId: _accountId);
      repository = DailyRecoveryRepository(
        store: store,
        ids: () =>
            '00000000-0000-4000-8000-${(++next).toString().padLeft(12, '0')}',
        clock: () => DateTime.utc(2026, 12, 3, 12),
      );
    });

    tearDown(() => database.close());

    test('setDailyRecovery sendet den ganzen Tag mit null-Werten', () async {
      await repository.save(
        DailyRecoveryDay(localDate: _day, restingHeartRateBpm: 56),
      );
      await repository.save(DailyRecoveryDay(localDate: _day, hrvSdnnMs: 51));

      // Ein wartender Stand je Tag: Der zweite Wert fasst den ersten.
      final mutation = (await store.readOutbox()).single;
      final body = mutation.body! as Map<String, dynamic>;
      expect(
        SyncPayloadCodec.serverOperation(mutation, body),
        'setDailyRecovery',
      );
      expect(SyncPayloadCodec.serverPayload(mutation, body, 0), {
        'dailyRecoveryDayId': dailyRecoveryDayId(_accountId, _day),
        'localDate': _day,
        'baseVersion': 0,
        'sleepMinutes': null,
        'restingHeartRateBpm': 56,
        'hrvSdnnMs': 51,
      });
    });

    test('der Tag eines anderen Geräts übernimmt die lokalen Werte', () async {
      await repository.save(
        DailyRecoveryDay(localDate: _day, restingHeartRateBpm: 56),
      );

      final adopted = await database.transaction(
        () => adoptLocalDay(
          database: database,
          accountId: _accountId,
          aggregateType: dailyRecoveryAggregateType,
          serverId: _serverId,
          snapshot: _values(sleep: 455, rate: 58),
          version: 3,
        ),
      );

      final merged = DailyRecoveryDay.fromJson(
        adopted!.workingCopy! as Map<String, dynamic>,
      );
      expect(merged.sleepMinutes, 455);
      expect(merged.restingHeartRateBpm, 56);
      final waiting = (await store.readOutbox()).single;
      expect(waiting.aggregateId, _serverId);
      expect(waiting.baseVersion, 3);
    });
  });

  group('Drei-Wege-Merge', () {
    Map<String, Object?>? merge(
      Map<String, dynamic> ours,
      Map<String, dynamic> theirs,
    ) => threeWayMerge(
      base: _values(sleep: 400, rate: 58),
      ours: ours,
      theirs: theirs,
      aggregateType: dailyRecoveryAggregateType,
    );

    test('verschiedene Felder beider Seiten ergänzen sich', () {
      final merged = merge(
        _values(sleep: 400, rate: 56),
        _values(sleep: 400, rate: 58, hrv: 51),
      );
      expect(merged!['restingHeartRateBpm'], 56);
      expect(merged['hrvSdnnMs'], 51);
      expect(merged['sleepMinutes'], 400);
    });

    test('verschiedene Werte desselben Felds sind ein Konflikt', () {
      expect(
        merge(_values(sleep: 400, rate: 56), _values(sleep: 400, rate: 57)),
        isNull,
      );
    });

    test('ein unzulässiger Stand ist ein Konflikt', () {
      expect(
        merge(_values(sleep: 400, rate: 151), _values(sleep: 400, rate: 58)),
        isNull,
      );
    });
  });
}
