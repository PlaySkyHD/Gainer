import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_body_composition_sync.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';

import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000000001';

/// Zählt Schreibversuche, um unnötige Einträge in die Warteschlange zu sehen.
class _CountingBody extends BodyRepository {
  _CountingBody({required super.store, super.ids, super.clock});

  int updates = 0;

  @override
  Future<bool> updateBodyComposition({
    required String localDate,
    double? bodyFatPercent,
    double? leanBodyMassKg,
  }) {
    updates++;
    return super.updateBodyComposition(
      localDate: localDate,
      bodyFatPercent: bodyFatPercent,
      leanBodyMassKg: leanBodyMassKg,
    );
  }
}

const _fat = scaleBodyFat;
const _lean = scaleLeanBodyMass;

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late BodyRepository body;
  late FakeHealthPlatform platform;
  late CheckInHealthCoordinator coordinator;
  late HealthBodyCompositionSync sync;
  // Dienstag, 1. Dezember 2026, mittags (lokale Zeit).
  final now = DateTime(2026, 12, 1, 12, 30);
  var id = 10;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _account);
    body = BodyRepository(
      store: store,
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => now.toUtc(),
    );
    platform = FakeHealthPlatform();
    coordinator = CheckInHealthCoordinator(
      platform: platform,
      authorization: HealthAuthorization(platform: platform),
      accountId: _account,
      clock: () => now,
    );
    sync = HealthBodyCompositionSync(
      health: coordinator,
      body: body,
      clock: () => now,
    );
  });

  tearDown(() => database.close());

  DailyCheckInInput input(String date, {int? steps, double weight = 81.55}) =>
      DailyCheckInInput(
        localDate: date,
        weightKg: weight,
        caloriesKcal: null,
        proteinGrams: null,
        carbohydrateGrams: null,
        fatGrams: null,
        steps: steps,
        sleepMinutes: null,
      );

  Future<DailyCheckIn> stored(String date) async => (await body.read()).checkIns
      .singleWhere((item) => item.value.localDate == date)
      .value;

  group('Tageswert aus Apple Health', () {
    test('je Tag gilt die jüngste Messung, wie beim Gewicht', () async {
      platform.bodyComposition = [
        _fat(DateTime(2026, 12, 1, 11, 6), 23.0),
        _fat(DateTime(2026, 12, 1, 7, 2), 24.1),
        _lean(DateTime(2026, 12, 1, 7, 2), 62.1),
        _lean(DateTime(2026, 12, 1, 11, 6), 62.79),
        _fat(DateTime(2026, 11, 30, 8), 23.4),
      ];

      final days = await coordinator.readBodyComposition(
        fromLocalDate: '2026-11-30',
        toLocalDate: '2026-12-01',
      );

      expect(days?.keys, unorderedEquals(['2026-12-01', '2026-11-30']));
      final first = days!['2026-12-01']!;
      expect(first.bodyFatPercent, 23.0);
      expect(first.leanBodyMassKg, 62.79);
      expect(first.bodyFatValues, {24.1, 23.0});
      expect(first.leanBodyMassValues, {62.1, 62.79});
      final second = days['2026-11-30']!;
      expect(second.bodyFatPercent, 23.4);
      expect(second.leanBodyMassKg, isNull);
      expect(second.leanBodyMassValues, isEmpty);
      expect(platform.healthAuthorizationRequests, 0);
      expect(
        platform.bodyCompositionReads.single.from,
        DateTime(2026, 11, 30).toUtc(),
      );
      // HealthKit lehnt ein Ende in der Zukunft ab: heute endet jetzt.
      expect(platform.bodyCompositionReads.single.to, now.toUtc());
    });

    test('Tag folgt der lokalen Zeit, nicht UTC', () async {
      // 00:30 lokal am 1. Dezember ist in UTC noch der 30. November.
      platform.bodyComposition = [_fat(DateTime(2026, 12, 1, 0, 30), 22.5)];

      final days = await coordinator.readBodyComposition(
        fromLocalDate: '2026-11-30',
        toLocalDate: '2026-12-01',
      );

      expect(days?.keys, ['2026-12-01']);
    });

    test('unplausible Werte zählen nicht, Rundung auf zwei Stellen', () async {
      platform.bodyComposition = [
        _fat(DateTime(2026, 12, 1, 9), 23.000000000000004),
        _fat(DateTime(2026, 12, 1, 10), 0),
        _fat(DateTime(2026, 12, 1, 10, 30), 80),
        _lean(DateTime(2026, 12, 1, 10), double.nan),
      ];

      final days = await coordinator.readBodyComposition(
        fromLocalDate: '2026-12-01',
        toLocalDate: '2026-12-01',
      );

      final only = days!.values.single;
      expect(days.keys.single, '2026-12-01');
      expect(only.bodyFatPercent, 23.0);
      expect(only.bodyFatValues, {23.0});
      expect(only.leanBodyMassKg, isNull);
    });

    test('Fehler liefern null, ohne Health leer; nie eine Ausnahme', () async {
      platform.bodyCompositionReadError = StateError('kein Zugriff');
      expect(
        await coordinator.readBodyComposition(
          fromLocalDate: '2026-12-01',
          toLocalDate: '2026-12-01',
        ),
        isNull,
      );
      platform
        ..bodyCompositionReadError = null
        ..available = false
        ..bodyComposition = [_fat(DateTime(2026, 12, 1, 9), 23)];
      expect(
        await coordinator.readBodyComposition(
          fromLocalDate: '2026-12-01',
          toLocalDate: '2026-12-01',
        ),
        isEmpty,
      );
    });
  });

  group('Speichern im Check-in', () {
    test('updateBodyComposition setzt die Werte und sendet sie mit', () async {
      await body.saveCheckIn(input('2026-12-01', steps: 4000));

      expect(
        await body.updateBodyComposition(
          localDate: '2026-12-01',
          bodyFatPercent: 23.0,
          leanBodyMassKg: 62.79,
        ),
        isTrue,
      );

      final value = await stored('2026-12-01');
      expect(value.bodyFatPercent, 23.0);
      expect(value.leanBodyMassKg, 62.79);
      expect(value.weightKg, 81.55);
      expect(value.steps, 4000);
      final outbox = await store.readOutbox(aggregateType: 'daily-check-in');
      final payload = SyncPayloadCodec.serverPayload(
        outbox.last,
        outbox.last.body! as Map<String, dynamic>,
        1,
      ) as Map<String, Object?>;
      final values = payload['values'] as Map<String, Object?>;
      expect(values['bodyFatPercent'], 23.0);
      expect(values['leanBodyMassKg'], 62.79);
    });

    test('ohne Check-in und bei gleichen Werten ändert sich nichts', () async {
      expect(
        await body.updateBodyComposition(
          localDate: '2026-12-01',
          bodyFatPercent: 23.0,
        ),
        isFalse,
      );
      expect((await body.read()).checkIns, isEmpty);

      await body.saveCheckIn(input('2026-12-01'));
      await body.updateBodyComposition(
        localDate: '2026-12-01',
        bodyFatPercent: 23.0,
      );
      expect(
        await body.updateBodyComposition(
          localDate: '2026-12-01',
          bodyFatPercent: 23.0,
        ),
        isFalse,
      );
    });

    test('null behält einen gespeicherten Wert', () async {
      await body.saveCheckIn(input('2026-12-01'));
      await body.updateBodyComposition(
        localDate: '2026-12-01',
        bodyFatPercent: 23.0,
        leanBodyMassKg: 62.79,
      );
      await body.updateBodyComposition(
        localDate: '2026-12-01',
        leanBodyMassKg: 62.5,
      );

      final value = await stored('2026-12-01');
      expect(value.bodyFatPercent, 23.0);
      expect(value.leanBodyMassKg, 62.5);
    });

    test('unplausible Werte werden abgelehnt', () async {
      await body.saveCheckIn(input('2026-12-01'));
      expect(
        () => body.updateBodyComposition(
          localDate: '2026-12-01',
          bodyFatPercent: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => body.updateBodyComposition(
          localDate: '2026-12-01',
          leanBodyMassKg: -1,
        ),
        throwsArgumentError,
      );
    });

    test(
      'Check-in speichern, Schritte und Health-Gewicht behalten die Werte',
      () async {
        await body.saveCheckIn(input('2026-12-01'));
        await body.updateBodyComposition(
          localDate: '2026-12-01',
          bodyFatPercent: 23.0,
          leanBodyMassKg: 62.79,
        );

        await body.saveCheckIn(input('2026-12-01', weight: 81.2));
        await body.updateSteps(localDate: '2026-12-01', steps: 9000);
        await body.recordRestingMeasurement(
          localDate: '2026-12-01',
          restingHeartRateBpm: 58,
          restingHrvMs: 52,
        );
        await body.importHealthWeight(
          probeId: 'probe-1',
          localDate: '2026-12-01',
          weightKg: 81.0,
          replaceExistingCheckIn: true,
          sessionGuard: () => true,
        );

        final value = await stored('2026-12-01');
        expect(value.weightKg, 81.0);
        expect(value.steps, 9000);
        expect(value.restingHrvMs, 52);
        expect(value.bodyFatPercent, 23.0);
        expect(value.leanBodyMassKg, 62.79);
      },
    );
  });

  group('Abgleich', () {
    test('übernimmt Messungen der letzten Tage in vorhandene Check-ins, '
        'erneuter Abgleich ändert nichts', () async {
      await body.saveCheckIn(input('2026-12-01'));
      await body.saveCheckIn(input('2026-11-28'));
      platform.bodyComposition = [
        _fat(DateTime(2026, 12, 1, 11, 6), 23.0),
        _lean(DateTime(2026, 12, 1, 11, 6), 62.79),
        _fat(DateTime(2026, 11, 28, 7), 23.6),
        // Kein Check-in an diesem Tag: bleibt in Apple Health liegen.
        _fat(DateTime(2026, 11, 29, 7), 23.5),
      ];

      expect(await sync.syncRecent(), 2);
      expect(await sync.syncRecent(), 0);

      final snapshot = await body.read();
      expect(snapshot.checkIns, hasLength(2));
      expect((await stored('2026-12-01')).bodyFatPercent, 23.0);
      expect((await stored('2026-12-01')).leanBodyMassKg, 62.79);
      expect((await stored('2026-11-28')).bodyFatPercent, 23.6);
      expect((await stored('2026-11-28')).leanBodyMassKg, isNull);
      final read = platform.bodyCompositionReads.first;
      expect(read.from, DateTime(2026, 9, 3).toUtc());
      expect(read.to, now.toUtc());
    });

    test('gespeicherte Werte lösen keinen Schreibversuch aus', () async {
      final counting = _CountingBody(
        store: store,
        ids: () =>
            '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
        clock: () => now.toUtc(),
      );
      final countingSync = HealthBodyCompositionSync(
        health: coordinator,
        body: counting,
        clock: () => now,
      );
      await counting.saveCheckIn(input('2026-12-01'));
      platform.bodyComposition = [
        _fat(DateTime(2026, 12, 1, 11, 6), 23.000000000000004),
        _lean(DateTime(2026, 12, 1, 11, 6), 62.79),
      ];

      expect(await countingSync.syncRecent(), 1);
      expect(counting.updates, 1);
      expect(await countingSync.syncRecent(), 0);
      expect(counting.updates, 1);
    });

    test(
      'eine Eingabe im Formular bleibt, eine Health-Messung wird ersetzt',
      () async {
        await body.saveCheckIn(
          const DailyCheckInInput(
            localDate: '2026-12-01',
            weightKg: 81.55,
            bodyFatPercent: 21,
          ),
        );
        platform.bodyComposition = [
          _fat(DateTime(2026, 12, 1, 7, 2), 24.1),
          _lean(DateTime(2026, 12, 1, 7, 2), 62.1),
        ];
        expect(await sync.syncRecent(), 1);
        expect((await stored('2026-12-01')).bodyFatPercent, 21);
        expect((await stored('2026-12-01')).leanBodyMassKg, 62.1);

        // Eine spätere Messung ersetzt den Health-Wert, nicht die Eingabe.
        platform.bodyComposition = [
          _fat(DateTime(2026, 12, 1, 7, 2), 24.1),
          _lean(DateTime(2026, 12, 1, 7, 2), 62.1),
          _fat(DateTime(2026, 12, 1, 11, 6), 23.0),
          _lean(DateTime(2026, 12, 1, 11, 6), 62.79),
        ];
        expect(await sync.syncRecent(), 1);
        expect((await stored('2026-12-01')).bodyFatPercent, 21);
        expect((await stored('2026-12-01')).leanBodyMassKg, 62.79);
      },
    );

    test('fettfreie Masse über dem Gewicht wird übergangen', () async {
      await body.saveCheckIn(input('2026-12-01', weight: 60));
      platform.bodyComposition = [
        _lean(DateTime(2026, 12, 1, 7), 62.79),
        _fat(DateTime(2026, 12, 1, 7), 23.0),
      ];

      await sync.syncRecent();

      expect((await stored('2026-12-01')).leanBodyMassKg, isNull);
      expect((await stored('2026-12-01')).bodyFatPercent, 23.0);
    });

    test('syncDay übernimmt den Tag nach dem Speichern', () async {
      platform.bodyComposition = [_fat(DateTime(2026, 11, 29, 7), 23.5)];
      expect(await sync.syncDay('2026-11-29'), isFalse);

      await body.saveCheckIn(input('2026-11-29'));
      expect(await sync.syncDay('2026-11-29'), isTrue);

      expect((await stored('2026-11-29')).bodyFatPercent, 23.5);
      expect(
        platform.bodyCompositionReads.last.from,
        DateTime(2026, 11, 29).toUtc(),
      );
      expect(
        platform.bodyCompositionReads.last.to,
        DateTime(2026, 11, 30).toUtc(),
      );
    });

    test('Fehler beim Lesen lassen die Check-ins unverändert', () async {
      await body.saveCheckIn(input('2026-12-01'));
      platform.bodyCompositionReadError = StateError('kein Zugriff');

      expect(await sync.syncRecent(), 0);
      expect((await stored('2026-12-01')).bodyFatPercent, isNull);
    });
  });
}
