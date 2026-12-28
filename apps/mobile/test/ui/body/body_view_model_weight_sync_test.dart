import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_measurement_imports.dart';
import 'package:gainer_mobile/data/repositories/health/health_weight_sync.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000000001';

/// Der Körper-Tab übernimmt das Gewicht aus Apple Health beim Laden und zeigt
/// eine Übernahme beim Öffnen der App sofort.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDatabase database;
  late BodyRepository repository;
  late FakeHealthPlatform platform;
  late MemoryHealthImportAuthorizationFlag flag;
  late HealthWeightSync sync;
  late BodyViewModel model;
  final now = DateTime(2026, 12, 9, 12);
  var id = 10;

  setUp(() async {
    database = LocalDatabase(NativeDatabase.memory());
    repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: _account),
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => now.toUtc(),
    );
    platform = FakeHealthPlatform()
      ..bodyMass = [
        BodyMassSample(
          uuid: 'scale-1',
          measuredAtUtc: DateTime(2026, 12, 9, 7).toUtc(),
          weightKilograms: 80.4,
          sourceName: 'Waage',
        ),
      ];
    flag = MemoryHealthImportAuthorizationFlag()..requested = true;
    sync = HealthWeightSync(
      platform: platform,
      authorization: HealthAuthorization(
        platform: platform,
        weightReadRequested: flag,
      ),
      body: repository,
      setting: MemoryHealthWeightAutoImportSetting(),
      clock: () => now,
    );
    await markWeightPulled(sync, platform);
    model = BodyViewModel(
      repository,
      measurementImports: HealthMeasurementImports(weight: sync),
    );
  });

  tearDown(() async {
    model.dispose();
    await sync.dispose();
    await database.close();
  });

  test('Laden übernimmt das Gewicht und zeigt den neuen Check-in', () async {
    await model.load();
    expect(await model.weightImport, 1);
    await Future<void>.delayed(Duration.zero);

    final value = model.snapshot!.checkIns.single.value;
    expect(value.localDate, '2026-12-09');
    expect(value.weightKg, 80.4);
    expect(platform.healthAuthorizationRequests, 0);
  });

  test('eine Übernahme beim Öffnen der App lädt die Check-ins neu', () async {
    flag.requested = false;
    await model.load();
    await model.weightImport;
    expect(model.snapshot!.checkIns, isEmpty);

    var notified = 0;
    model.addListener(() => notified++);
    flag.requested = true;
    await sync.run();
    await Future<void>.delayed(Duration.zero);

    expect(model.snapshot!.checkIns.single.value.weightKg, 80.4);
    expect(notified, greaterThan(0));
  });
}
