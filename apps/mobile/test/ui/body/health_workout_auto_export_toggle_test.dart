import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_workout_auto_exporter.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_screen.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_view_model.dart';

import '../../support/fake_health_platform.dart';

const _accountId = '00000000-0000-4000-8000-000000000007';

class _CardioHealth implements CardioHealthPlatform {
  @override
  Future<void> requestWriteAuthorization() async {}

  @override
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export,
  ) async => throw UnimplementedError();
}

class _SyncPlatform implements HealthWorkoutSyncPlatform {
  var accessReads = 0;
  var requests = 0;

  @override
  Future<HealthWorkoutWriteAccess> workoutWriteAccess() async {
    accessReads++;
    return HealthWorkoutWriteAccess.notDetermined;
  }

  @override
  Future<void> requestWorkoutSyncAuthorization() async => requests++;

  @override
  Future<bool> deleteExportedWorkout(String syncIdentifier) async => false;
}

void main() {
  late LocalDatabase database;
  late _SyncPlatform platform;
  late HealthReviewViewModel viewModel;
  late HealthWorkoutAutoExporter exporter;
  late InstallationHealthWorkoutAutoExportSetting setting;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    final store = LocalSyncStore(database: database, accountId: _accountId);
    final coordinator = HealthReviewCoordinator(
      store: store,
      bodyRepository: BodyRepository(store: store),
      platform: FakeHealthPlatform(),
      accountId: _accountId,
      currentSessionIdentity: () =>
          const HealthSessionIdentity(accountId: _accountId, generation: 1),
    );
    viewModel = HealthReviewViewModel(
      coordinator,
      trainingPreferences: TrainingPreferences(store: store),
    );
    platform = _SyncPlatform();
    setting = InstallationHealthWorkoutAutoExportSetting(database);
    exporter = HealthWorkoutAutoExporter(
      platform: platform,
      store: store,
      workouts: coordinator,
      cardio: CardioHealthExporter(
        store: store,
        repository: CardioRepository(store: store),
        platform: _CardioHealth(),
      ),
      setting: setting,
    );
  });

  tearDown(() async {
    await exporter.dispose();
    await database.close();
  });

  Future<void> pumpScreen(WidgetTester tester, {double textScale = 1}) async {
    await tester.pumpWidget(
      CupertinoApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: HealthReviewScreen(
          viewModel: viewModel,
          workoutAutoExport: exporter,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final row = find.byKey(const ValueKey('health-workout-auto-export'));
  GainerSwitch switchOf(WidgetTester tester) => tester.widget<GainerSwitch>(
    find.descendant(of: row, matching: find.byType(GainerSwitch)),
  );

  testWidgets('the switch is on by default and remembers turning it off', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(row, findsOneWidget);
    expect(find.text('Trainings automatisch sichern'), findsOneWidget);
    expect(switchOf(tester).value, isTrue);
    // Der Bildschirm fragt nie selbst nach Apple Health.
    expect(platform.requests, 0);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchOf(tester).value, isFalse);
    expect(await tester.runAsync(setting.isEnabled), isFalse);
    expect(platform.accessReads, 0);
  });

  testWidgets('turning it back on catches up without asking', (tester) async {
    await tester.runAsync(() => setting.setEnabled(false));
    await pumpScreen(tester);
    expect(switchOf(tester).value, isFalse);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchOf(tester).value, isTrue);
    expect(await tester.runAsync(setting.isEnabled), isTrue);
    expect(platform.accessReads, 1);
    expect(platform.requests, 0);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('the section fits at text scale $scale', (tester) async {
      await pumpScreen(tester, textScale: scale);
      expect(row, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
