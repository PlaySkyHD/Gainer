import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';

import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000000001';

/// Der Nutzer löst den Import nie selbst aus: Öffnen des Körper-Tabs und
/// Speichern des Check-ins übernehmen die Waagenwerte aus Apple Health.
void main() {
  late LocalDatabase database;
  late BodyRepository repository;
  late FakeHealthPlatform platform;
  late BodyViewModel model;
  final now = DateTime(2026, 12, 1, 12);
  var id = 10;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: _account),
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      clock: () => now.toUtc(),
    );
    platform = FakeHealthPlatform()
      ..bodyComposition = [
        BodyCompositionSample(
          metric: BodyCompositionMetric.bodyFatPercent,
          measuredAtUtc: DateTime(2026, 12, 1, 11, 6).toUtc(),
          value: 23,
          sourceName: 'RENPHO Health',
        ),
        BodyCompositionSample(
          metric: BodyCompositionMetric.leanBodyMassKg,
          measuredAtUtc: DateTime(2026, 12, 1, 11, 6).toUtc(),
          value: 62.79,
          sourceName: 'RENPHO Health',
        ),
      ];
    model = BodyViewModel(
      repository,
      health: CheckInHealthCoordinator(
        platform: platform,
        accountId: _account,
        clock: () => now,
      ),
    );
  });

  tearDown(() async {
    model.dispose();
    await database.close();
  });

  test('Öffnen übernimmt neue Waagenwerte in den Check-in', () async {
    await repository.saveCheckIn(
      const DailyCheckInInput(localDate: '2026-12-01', weightKg: 81.55),
    );

    await model.load();

    final value = model.snapshot!.checkIns.single.value;
    expect(value.bodyFatPercent, 23);
    expect(value.leanBodyMassKg, 62.79);
    expect(platform.checkInAuthorizations, 0);
  });

  test('neuer Check-in bekommt die Messung des Tages beim Speichern', () async {
    await model.saveCheckIn(localDate: '2026-12-01', weightKg: 81.55);

    final value = model.snapshot!.checkIns.single.value;
    expect(model.errorMessage, isNull);
    expect(value.weightKg, 81.55);
    expect(value.bodyFatPercent, 23);
    expect(value.leanBodyMassKg, 62.79);
  });

  test('ohne Health-Zugriff speichert der Check-in trotzdem', () async {
    platform.readError = StateError('kein Zugriff');

    await model.saveCheckIn(localDate: '2026-12-01', weightKg: 81.55);

    final value = model.snapshot!.checkIns.single.value;
    expect(model.errorMessage, isNull);
    expect(value.bodyFatPercent, isNull);
  });
}
