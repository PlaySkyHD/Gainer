import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_measurement_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/waist_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';

import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000001217';
const _today = '2026-12-12';
const _earlier = '2026-12-10';
const _ownToday = 'gainer-checkin-$_account-$_today-waist';

void main() {
  late LocalDatabase database;
  late BodyMeasurementRepository measurements;
  late FakeHealthPlatform platform;
  late MemoryHealthWaistDeleteSetting setting;
  late WaistHealthCoordinator coordinator;
  final now = DateTime(2026, 12, 12, 18, 30);
  var id = 10;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    measurements = BodyMeasurementRepository(
      store: LocalSyncStore(database: database, accountId: _account),
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => now,
    );
    platform = FakeHealthPlatform();
    setting = MemoryHealthWaistDeleteSetting();
    coordinator = WaistHealthCoordinator(
      platform: platform,
      accountId: _account,
      authorization: HealthAuthorization(platform: platform),
      measurements: measurements,
      deleteSetting: setting,
      clock: () => now,
    );
  });

  tearDown(() => database.close());

  WaistSample foreign([double centimeters = 85]) => WaistSample(
    uuid: 'foreign',
    measuredAtUtc: DateTime(2026, 12, 12, 7).toUtc(),
    centimeters: centimeters,
    sourceName: 'Maßband',
  );

  Future<void> save(String day, double centimeters) async {
    await measurements.change(day, {BodyMeasure.waist: centimeters});
    await coordinator.writeSaved(day, centimeters);
  }

  group('Schreiben', () {
    test('heute zum Speicherzeitpunkt, frühere Tage um 12 Uhr', () async {
      await save(_today, 82.5);
      await save(_earlier, 83);

      expect(platform.waistWrites, [
        (cm: 82.5, at: now.toUtc(), id: _ownToday),
        (
          cm: 83.0,
          at: DateTime(2026, 12, 10, 12).toUtc(),
          id: 'gainer-checkin-$_account-$_earlier-waist',
        ),
      ]);
      expect(platform.healthAuthorizationRequests, greaterThan(0));
    });

    test(
      'eine Korrektur ersetzt den Wert, auch neben einer fremden Messung',
      () async {
        await save(_today, 82.5);
        platform.waist = [...platform.waist, foreign()];
        await save(_today, 81);

        expect(
          platform.waist
              .where((sample) => sample.syncIdentifier == _ownToday)
              .map((sample) => sample.centimeters),
          [81],
        );
      },
    );

    test(
      'eine fremde Messung ohne Gainer-Wert verhindert das Schreiben',
      () async {
        platform.waist = [foreign()];
        await save(_today, 82.5);
        expect(platform.waistWrites, isEmpty);

        // Außerhalb der Grenzen zählt sie nicht.
        platform.waist = [foreign(8.5)];
        await save(_today, 82);
        expect(platform.waistWrites.single.cm, 82);
      },
    );

    test(
      'Lesefehler, Schreibfehler und fehlende Freigabe bleiben still',
      () async {
        platform.waistReadError = StateError('locked');
        await save(_today, 82.5);
        expect(platform.waistWrites, isEmpty);

        platform
          ..waistReadError = null
          ..writeError = StateError('denied');
        await save(_today, 82);
        expect(platform.waistWrites, isEmpty);

        platform
          ..writeError = null
          ..available = false;
        await save(_today, 81);
        expect(platform.waistWrites, isEmpty);
        expect((await measurements.read(_today))![BodyMeasure.waist], 81);
      },
    );

    test(
      'ein inzwischen gelöschter oder geänderter Wert geht nicht hinaus',
      () async {
        final gate = Completer<void>();
        platform.waistGate = gate.future;
        await measurements.change(_today, {BodyMeasure.waist: 82.5});
        final first = coordinator.writeSaved(_today, 82.5);
        await pumpEventQueue();
        await measurements.change(_today, {BodyMeasure.waist: 81});
        final second = coordinator.writeSaved(_today, 81);
        gate.complete();
        await Future.wait([first, second]);

        expect(platform.waistWrites.map((write) => write.cm), [81]);
      },
    );
  });

  group('Löschen', () {
    test(
      'fragt nur mit Gainers Wert des Tages und stellt keine Anfrage',
      () async {
        expect(await coordinator.deletionOf(_today), HealthWaistDelete.keep);
        platform.waist = [foreign()];
        expect(await coordinator.deletionOf(_today), HealthWaistDelete.keep);

        platform.waist = [];
        await save(_today, 82.5);
        final requests = platform.healthAuthorizationRequests;
        expect(await coordinator.deletionOf(_today), HealthWaistDelete.ask);
        expect(await coordinator.deletionOf(_earlier), HealthWaistDelete.keep);

        setting.choice = HealthWaistDelete.delete;
        expect(await coordinator.deletionOf(_today), HealthWaistDelete.delete);
        setting.choice = HealthWaistDelete.keep;
        final reads = platform.waistReads;
        expect(await coordinator.deletionOf(_today), HealthWaistDelete.keep);
        expect(platform.waistReads, reads);
        expect(platform.healthAuthorizationRequests, requests);
      },
    );

    test('findet Gainers Wert nach einem Zeitzonenwechsel am Nachbartag; '
        'fremde Messungen von dort zählen nicht', () async {
      WaistSample neighbour(String? syncIdentifier) => WaistSample(
        uuid: syncIdentifier ?? 'foreign-neighbour',
        measuredAtUtc: DateTime(2026, 12, 11, 18).toUtc(),
        centimeters: 82.5,
        sourceName: syncIdentifier == null ? 'Maßband' : 'Gainer',
        syncIdentifier: syncIdentifier,
      );
      platform.waist = [neighbour(_ownToday), foreign()];
      expect(await coordinator.deletionOf(_today), HealthWaistDelete.ask);
      await save(_today, 81);
      expect(platform.waistWrites.single.cm, 81);

      platform.waist = [neighbour(null)];
      await save(_today, 80);
      expect(platform.waistWrites.last.cm, 80);
    });

    test('Fehler beim Prüfen lässt Apple Health unberührt', () async {
      await save(_today, 82.5);
      platform.waistReadError = StateError('locked');
      expect(await coordinator.deletionOf(_today), HealthWaistDelete.keep);
    });

    testWidgets('wartet höchstens eine Sekunde', (tester) async {
      platform.waistGate = Completer<void>().future;
      HealthWaistDelete? result;
      unawaited(coordinator.deletionOf(_today).then((value) => result = value));
      await tester.pump(const Duration(milliseconds: 999));
      expect(result, isNull);
      await tester.pump(const Duration(milliseconds: 1));
      expect(result, HealthWaistDelete.keep);
    });

    test('entfernt genau Gainers Wert und meldet Fehler', () async {
      await save(_today, 82.5);
      platform.waist = [...platform.waist, foreign()];

      expect(await coordinator.deleteOwnValue(_today), isTrue);
      expect(platform.waistDeletes, [_ownToday]);
      expect(platform.waist.single.uuid, 'foreign');

      platform.waistDeleteError = StateError('denied');
      expect(await coordinator.deleteOwnValue(_today), isFalse);
    });

    test(
      'die gemerkte Auswahl liegt je Installation, Unbekanntes fragt',
      () async {
        final installed = InstallationHealthWaistDeleteSetting(database);
        expect(await installed.read(), HealthWaistDelete.ask);
        await installed.write(HealthWaistDelete.delete);
        expect(await installed.read(), HealthWaistDelete.delete);
        final row = await database
            .select(database.installationMetadata)
            .getSingle();
        expect((row.key, row.value), ('health-waist-delete', 'delete'));

        await database
            .into(database.installationMetadata)
            .insertOnConflictUpdate(
              InstallationMetadataCompanion.insert(
                key: 'health-waist-delete',
                value: 'later',
              ),
            );
        expect(await installed.read(), HealthWaistDelete.ask);
      },
    );
  });
}
