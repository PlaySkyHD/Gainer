import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_workout_auto_exporter.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_screen.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_view_model.dart';

import '../../support/fake_health_platform.dart';

const _accountId = '00000000-0000-4000-8000-000000000007';

class _CardioHealth implements CardioHealthPlatform {
  @override
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export, {
    GpsTrack? route,
  }) async => throw UnimplementedError();
}

class _SyncPlatform implements HealthWorkoutSyncPlatform {
  var access = HealthWorkoutWriteAccess.notDetermined;
  var accessReads = 0;

  @override
  Future<HealthWorkoutWriteAccess> workoutWriteAccess() async {
    accessReads++;
    return access;
  }

  var samplesPending = false;

  @override
  Future<bool> workoutSyncAuthorizationPending() async =>
      access == HealthWorkoutWriteAccess.notDetermined || samplesPending;

  @override
  Future<bool> deleteExportedWorkout(String syncIdentifier) async => false;
}

void main() {
  late LocalDatabase database;
  late _SyncPlatform platform;
  late HealthReviewViewModel viewModel;
  late HealthWorkoutAutoExporter exporter;
  late InstallationHealthWorkoutAutoExportSetting setting;
  late FakeHealthPlatform health;

  setUp(() {
    health = FakeHealthPlatform();
    final authorization = HealthAuthorization(platform: health);
    database = LocalDatabase(NativeDatabase.memory());
    final store = LocalSyncStore(database: database, accountId: _accountId);
    final coordinator = HealthReviewCoordinator(
      store: store,
      bodyRepository: BodyRepository(store: store),
      platform: health,
      authorization: authorization,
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
        authorization: authorization,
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
    expect(health.healthAuthorizationRequests, 0);
    final readsBefore = platform.accessReads;

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchOf(tester).value, isFalse);
    expect(await tester.runAsync(setting.isEnabled), isFalse);
    // Ausschalten startet keinen Lauf.
    expect(platform.accessReads, readsBefore);
  });

  testWidgets('turning it back on catches up without asking', (tester) async {
    await tester.runAsync(() => setting.setEnabled(false));
    await pumpScreen(tester);
    expect(switchOf(tester).value, isFalse);
    final readsBefore = platform.accessReads;

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();

    expect(switchOf(tester).value, isTrue);
    expect(await tester.runAsync(setting.isEnabled), isTrue);
    // Der Nachholauf liest den Zugriff, fragt aber nicht.
    expect(platform.accessReads, readsBefore + 1);
    expect(health.healthAuthorizationRequests, 0);
  });

  final asksOnce = find.textContaining('fragt einmal');
  final howToAllow = find.textContaining(
    'Health → Datenzugriff & Geräte → Gainer',
  );

  testWidgets('without a decision the footer says Gainer asks once', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(asksOnce, findsOneWidget);
    expect(howToAllow, findsNothing);
    expect(health.healthAuthorizationRequests, 0);
  });

  testWidgets('denied access explains how to allow it in iOS', (tester) async {
    platform.access = HealthWorkoutWriteAccess.denied;
    await pumpScreen(tester);

    expect(howToAllow, findsOneWidget);
    expect(asksOnce, findsNothing);
    expect(health.healthAuthorizationRequests, 0);
  });

  testWidgets('allowed access shows neither hint', (tester) async {
    platform.access = HealthWorkoutWriteAccess.authorized;
    await pumpScreen(tester);

    expect(howToAllow, findsNothing);
    expect(asksOnce, findsNothing);
  });

  testWidgets('allowed workouts with open heart-rate rights say cardio waits '
      'for the next question', (tester) async {
    platform
      ..access = HealthWorkoutWriteAccess.authorized
      ..samplesPending = true;
    await pumpScreen(tester);

    expect(find.textContaining('bis dahin warten Cardio-Einheiten'), findsOne);
    expect(howToAllow, findsNothing);
    expect(health.healthAuthorizationRequests, 0);
  });

  testWidgets('returning from the iOS settings reads the access again', (
    tester,
  ) async {
    platform.access = HealthWorkoutWriteAccess.denied;
    await pumpScreen(tester);
    expect(howToAllow, findsOneWidget);

    platform.access = HealthWorkoutWriteAccess.authorized;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(howToAllow, findsNothing);
    expect(health.healthAuthorizationRequests, 0);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('the section fits at text scale $scale', (tester) async {
      await pumpScreen(tester, textScale: scale);
      expect(row, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the denied hint fits at text scale $scale', (tester) async {
      platform.access = HealthWorkoutWriteAccess.denied;
      await pumpScreen(tester, textScale: scale);
      await tester.scrollUntilVisible(
        howToAllow,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(howToAllow, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
