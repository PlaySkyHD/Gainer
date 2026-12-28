import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_measurement_repository.dart';
import 'package:gainer_mobile/data/repositories/body/waist_import_ledger.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_waist_sync.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000001217';
const _today = '2026-12-12';
const _waist = BodyMeasure.waist;
const _hip = BodyMeasure.hip;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDatabase database;
  late LocalSyncStore store;
  late BodyMeasurementRepository measurements;
  late FakeHealthPlatform platform;
  late MemoryHealthImportAuthorizationFlag flag;
  late InstallationHealthWaistAutoImportSetting setting;
  late HealthWaistSync sync;
  final now = DateTime(2026, 12, 12, 12);
  var id = 10;

  HealthWaistSync create() => HealthWaistSync(
    platform: platform,
    measurements: measurements,
    authorization: HealthAuthorization(
      platform: platform,
      weightReadRequested: flag,
    ),
    setting: setting,
    clock: () => now,
  );

  setUp(() async {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _account);
    measurements = BodyMeasurementRepository(
      store: store,
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => now,
    );
    platform = FakeHealthPlatform();
    flag = MemoryHealthImportAuthorizationFlag()..requested = true;
    setting = InstallationHealthWaistAutoImportSetting(database);
    sync = create();
    expect(await sync.onPullCompleted(sync.foregroundPhase), 0);
  });

  tearDown(() async {
    await sync.dispose();
    await database.close();
  });

  WaistSample tape(
    String uuid,
    double centimeters, {
    int hour = 7,
    DateTime? at,
    String? syncIdentifier,
  }) => WaistSample(
    uuid: uuid,
    measuredAtUtc: (at ?? DateTime(2026, 12, 12, hour)).toUtc(),
    centimeters: centimeters,
    sourceName: 'Maßband',
    syncIdentifier: syncIdentifier,
  );

  Future<Map<BodyMeasure, double>?> stored([String day = _today]) async =>
      (await measurements.read(day))?.values;

  Future<void> enter(double? centimeters) =>
      measurements.change(_today, {_waist: centimeters});

  group('Übernahme je Tag', () {
    test('leerer Tag: die jüngste Messung, einmal gemeldet', () async {
      platform.waist = [tape('b', 83.4, hour: 9), tape('a', 84)];
      var notified = 0;
      sync.changes.addListener(() => notified++);

      expect(await sync.run(), 1);
      expect(await sync.run(), 0);

      expect(await stored(), {_waist: 83.4});
      expect(notified, 1);
      final outbox = await store.readOutbox();
      expect(outbox, hasLength(1));
      expect('${outbox.single.body}', isNot(contains('probeIds')));
    });

    test('ein Tag nur mit Hüfte behält sie', () async {
      await measurements.change(_today, {_hip: 98});
      platform.waist = [tape('a', 83.4)];

      expect(await sync.run(), 1);
      expect(await stored(), {_waist: 83.4, _hip: 98});
    });

    test('eine eingetragene Taille bleibt, auch bei neuen Messungen', () async {
      await enter(82);
      platform.waist = [tape('a', 83.4)];
      expect(await sync.run(), 0);
      platform.waist = [...platform.waist, tape('b', 85, hour: 9)];
      expect(await sync.run(), 0);
      expect(await stored(), {_waist: 82});
    });

    test('nach dem Löschen der Eingabe kommt keine bekannte Messung', () async {
      await enter(82);
      platform.waist = [tape('a', 83.4)];
      await sync.run();
      await enter(null);

      expect(await sync.run(), 0);
      expect(await stored(), isEmpty);
    });

    test('eine übernommene Taille weicht nur einer neueren Messung', () async {
      platform.waist = [tape('a', 83.4)];
      await sync.run();
      platform.waist = [tape('a', 83.4), tape('b', 82.9, hour: 9)];

      expect(await sync.run(), 1);
      expect(await stored(), {_waist: 82.9});

      // Die neuere verschwindet in Apple Health: Die ältere ist bekannt.
      platform.waist = [tape('a', 83.4)];
      expect(await sync.run(), 0);
      expect(await stored(), {_waist: 82.9});
    });

    test(
      'übernommen laut Ledger, obwohl die Messung in Apple Health fehlt',
      () async {
        platform.waist = [tape('a', 83.4)];
        await sync.run();
        platform.waist = [tape('b', 82.9, hour: 9)];

        expect(await sync.run(), 1);
        expect(await stored(), {_waist: 82.9});
      },
    );

    test('eine ältere Messung, die später ankommt, ersetzt nichts', () async {
      platform.waist = [tape('a', 82, hour: 10)];
      await sync.run();
      platform.waist = [tape('late', 84, hour: 8)];

      expect(await sync.run(), 0);
      expect(await stored(), {_waist: 82});

      platform.waist = [...platform.waist, tape('new', 81, hour: 11)];
      expect(await sync.run(), 1);
      expect(await stored(), {_waist: 81});
    });

    test('eine neue Messung mit demselben Zeitpunkt ersetzt', () async {
      platform.waist = [tape('a', 83.4)];
      await sync.run();
      platform.waist = [tape('corrected', 82.4)];

      expect(await sync.run(), 1);
      expect(await stored(), {_waist: 82.4});
    });

    for (final (name, newFirst) in const [
      ('zuletzt', false),
      ('zuerst', true),
    ]) {
      test('neben der alten mit demselben Zeitpunkt zählt die neue, auch wenn '
          'Apple Health sie $name liefert', () async {
        // Die Kennungen sortieren gegen die Ankunft.
        final old = tape('z-old', 83.4);
        final added = tape('a-new', 82.4);
        platform.waist = [old];
        await sync.run();
        platform.waist = newFirst ? [added, old] : [old, added];

        expect(await sync.run(), 1);
        expect(await stored(), {_waist: 82.4});
        expect(await sync.run(), 0);

        // Beide sind bekannt: Geleert bleibt leer.
        await enter(null);
        expect(await sync.run(), 0);
        expect(await stored(), isEmpty);
      });
    }

    test('ein anderer fremder Health-Wert des Tages weicht der jüngsten, auch '
        'ohne Vermerk im Ledger', () async {
      // Etwa von einem anderen Gerät übernommen und per Sync gekommen.
      await enter(83.4);
      platform.waist = [tape('a', 83.4), tape('b', 82.9, hour: 9)];

      expect(await sync.run(), 1);
      expect(await stored(), {_waist: 82.9});
    });

    test('eine ältere Messung mit gleichem Wert macht die übernommene nicht '
        'älter', () async {
      platform.waist = [tape('a', 82, hour: 10)];
      await sync.run();
      platform.waist = [tape('same', 82, hour: 7)];
      await sync.run();
      platform.waist = [...platform.waist, tape('between', 84, hour: 8)];

      expect(await sync.run(), 0);
      expect(await stored(), {_waist: 82});
    });

    test('dieselbe Messung zählt nach einem Zeitzonenwechsel nicht am '
        'Nachbartag', () async {
      final at = DateTime(2026, 12, 11, 20).toUtc();
      HealthWaistCandidate day(String localDate) => (
        localDate: localDate,
        latest: [(id: 'a', cm: 83.4)],
        latestAtUtc: at,
        probeIds: {'a'},
        valuesOfDay: {83.4},
      );
      Future<int> import(String localDate) => measurements.autoImportWaist([
        day(localDate),
      ], sessionGuard: () => true);

      expect(await import('2026-12-11'), 1);
      expect(await import(_today), 0);
      expect(await stored(), isNull);
    });

    test('ein gleicher Wert wird nur vermerkt', () async {
      await enter(83.4);
      platform.waist = [tape('a', 83.42)];
      expect(await sync.run(), 0);
      expect(await store.readOutbox(), hasLength(1));

      platform.waist = [...platform.waist, tape('b', 82.9, hour: 9)];
      expect(await sync.run(), 1);
      expect(await stored(), {_waist: 82.9});
    });

    test('geleert bleibt leer, bis eine neue Messung kommt', () async {
      platform.waist = [tape('a', 83.4), tape('b', 83, hour: 9)];
      await sync.run();
      await enter(null);
      expect(await sync.run(), 0);

      // Auch nach einem Neustart und wenn nur die ältere übrig ist.
      platform.waist = [tape('a', 83.4)];
      final restarted = create();
      addTearDown(restarted.dispose);
      expect(await restarted.onPullCompleted(restarted.foregroundPhase), 0);
      expect(await stored(), isEmpty);

      platform.waist = [...platform.waist, tape('c', 82, hour: 10)];
      expect(await sync.run(), 1);
      expect(await stored(), {_waist: 82});
    });
  });

  group('Was zählt', () {
    test('gerundet auf 0,1 cm in den Grenzen 40 bis 250', () async {
      platform.waist = [
        for (final (day, value) in const [
          (1, 39.94),
          (2, 39.96),
          (3, 250.04),
          (4, 250.06),
          (5, 82.46),
          (6, double.nan),
        ])
          tape('$day', value, at: DateTime(2026, 12, day, 8)),
      ];

      expect(await sync.run(), 3);
      expect(
        {
          for (final day in await measurements.readAll())
            day.localDate: day[_waist],
        },
        {'2026-12-02': 40, '2026-12-03': 250, '2026-12-05': 82.5},
      );
    });

    test(
      'eine unplausible jüngste Messung verdeckt die ältere nicht',
      () async {
        platform.waist = [tape('a', 83.4), tape('b', 8.3, hour: 9)];
        expect(await sync.run(), 1);
        expect(await stored(), {_waist: 83.4});
      },
    );

    test('von Gainer Geschriebenes nie', () async {
      platform.waist = [
        tape('a', 83.4, syncIdentifier: '${checkInSyncPrefix}x-$_today-waist'),
        WaistSample(
          uuid: 'b',
          measuredAtUtc: DateTime(2026, 12, 12, 8).toUtc(),
          centimeters: 84,
          sourceName: 'Gainer',
        ),
      ];
      expect(await sync.run(), 0);
      expect(await stored(), isNull);
    });

    test('90 Tage mit heute, nichts davor', () async {
      platform.waist = [
        tape('in', 84, at: DateTime(2026, 9, 14)),
        tape('out', 85, at: DateTime(2026, 9, 13, 23, 59)),
      ];
      expect(await sync.run(), 1);
      expect(await stored('2026-09-14'), {_waist: 84});
      expect(await stored('2026-09-13'), isNull);
    });
  });

  group('Schalter und Auslöser', () {
    test(
      'ausgeschaltet liest und übernimmt nichts, unabhängig vom Gewicht',
      () async {
        platform.waist = [tape('a', 83.4)];
        await sync.setEnabled(false);
        platform.waistReads = 0;

        expect(await sync.run(), 0);
        expect(platform.waistReads, 0);
        expect(platform.healthAuthorizationRequests, 0);
        final rows = await database.select(database.installationMetadata).get();
        expect(rows.map((row) => row.key), ['health-waist-auto-import']);
      },
    );

    test('Ausschalten während eines Laufs beendet ihn', () async {
      final gate = Completer<void>();
      platform
        ..waist = [tape('a', 83.4)]
        ..waistGate = gate.future;
      final run = sync.run();
      await pumpEventQueue();
      await sync.setEnabled(false);
      gate.complete();

      expect(await run, 0);
      expect(await stored(), isNull);
    });

    test(
      'der Guard beendet die Übernahme vor dem nächsten Tag und im Commit',
      () async {
        HealthWaistCandidate day(String localDate) => (
          localDate: localDate,
          latest: [(id: localDate, cm: 83.4)],
          latestAtUtc: now.toUtc(),
          probeIds: {localDate},
          valuesOfDay: {83.4},
        );
        var checks = 0;
        // Gilt vor dem ersten Tag, nicht mehr in dessen Commit.
        final changed = await measurements.autoImportWaist([
          day('2026-12-10'),
          day('2026-12-11'),
        ], sessionGuard: () => checks++ == 0);

        expect(changed, 0);
        expect(await measurements.readAll(), isEmpty);
        expect(
          await store.readSyncMetadata(healthWaistImportLedgerKey),
          isNull,
        );
      },
    );

    test('ohne Pull, ohne Freigabe und bei Fehlern geschieht nichts', () async {
      platform.waist = [tape('a', 83.4)];
      final fresh = create();
      addTearDown(fresh.dispose);
      expect(await fresh.run(), 0);

      flag.requested = false;
      expect(await sync.run(), 0);
      flag.requested = true;
      platform.waistReadError = StateError('not determined');
      expect(await sync.run(), 0);

      expect(await stored(), isNull);
      expect(platform.healthAuthorizationRequests, 0);
    });

    test('eine Eingabe während des Laufs bleibt', () async {
      final gate = Completer<void>();
      platform
        ..waist = [tape('a', 83.4)]
        ..waistGate = gate.future;
      final run = sync.run();
      await pumpEventQueue();
      final entered = enter(80);
      gate.complete();
      await entered;

      expect(await run, 0);
      expect(await stored(), {_waist: 80});
    });
  });
}
