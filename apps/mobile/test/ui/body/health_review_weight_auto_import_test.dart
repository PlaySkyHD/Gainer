import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_measurement_imports.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_weight_sync.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_screen.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_view_model.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _account = '00000000-0000-4000-8000-000000000007';
final _now = DateTime(2026, 12, 9, 12);

/// Schalter „Gewicht automatisch übernehmen“ unter „Mehr → Apple Health“.
void main() {
  late LocalDatabase database;
  late BodyRepository body;
  late FakeHealthPlatform health;
  late MemoryHealthImportAuthorizationFlag flag;
  late MemoryHealthWeightAutoImportSetting setting;
  late HealthWeightSync sync;
  late HealthReviewViewModel viewModel;

  setUp(() async {
    database = LocalDatabase(NativeDatabase.memory());
    final store = LocalSyncStore(database: database, accountId: _account);
    body = BodyRepository(store: store, clock: () => _now.toUtc());
    health = FakeHealthPlatform()
      ..bodyMass = [
        BodyMassSample(
          uuid: 'scale-1',
          measuredAtUtc: DateTime(2026, 12, 9, 7).toUtc(),
          weightKilograms: 80.4,
          sourceName: 'Waage',
        ),
      ];
    flag = MemoryHealthImportAuthorizationFlag();
    setting = MemoryHealthWeightAutoImportSetting();
    sync = HealthWeightSync(
      platform: health,
      authorization: HealthAuthorization(
        platform: health,
        weightReadRequested: flag,
      ),
      body: body,
      setting: setting,
      clock: () => _now,
    );
    await markWeightPulled(sync, health);
    viewModel = HealthReviewViewModel(
      HealthReviewCoordinator(
        store: store,
        bodyRepository: body,
        platform: health,
        authorization: HealthAuthorization(platform: health),
        accountId: _account,
        currentSessionIdentity: () =>
            const HealthSessionIdentity(accountId: _account, generation: 1),
        clock: () => _now,
      ),
      trainingPreferences: TrainingPreferences(store: store),
    );
  });

  tearDown(() async {
    await sync.dispose();
    await database.close();
  });

  Future<void> pumpScreen(WidgetTester tester, {double textScale = 1}) async {
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forBrightness(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: HealthReviewScreen(
          viewModel: viewModel,
          measurementImports: HealthMeasurementImports(weight: sync),
          clock: () => _now,
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Finder weightSwitch() => find.descendant(
    of: find.byKey(const ValueKey('health-weight-auto-import')),
    matching: find.byType(GainerSwitch),
  );

  bool switchValue(WidgetTester tester) =>
      tester.widget<GainerSwitch>(weightSwitch()).value;

  for (final scale in [1.3, 2.0]) {
    testWidgets('Schalter ist standardmäßig an und erklärt den Server-Sync '
        '(Textgröße $scale)', (tester) async {
      await pumpScreen(tester, textScale: scale);

      expect(find.text('Gewicht automatisch übernehmen'), findsOneWidget);
      expect(switchValue(tester), isTrue);
      expect(
        find.textContaining('mit dem Gainer-Server synchronisiert'),
        findsOneWidget,
      );
      // Noch nie gefragt: die Fußzeile nennt, wann die Übernahme startet.
      expect(find.textContaining('Startet, sobald Gainer'), findsOneWidget);
      expect(health.healthAuthorizationRequests, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Ausschalten speichert und fragt nichts an', (tester) async {
    await pumpScreen(tester);

    await tester.tap(weightSwitch());
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(setting.enabled, isFalse);
    expect(switchValue(tester), isFalse);
    expect(health.healthAuthorizationRequests, 0);
  });

  testWidgets('Einschalten fragt den Gewicht-Lesezugriff an und übernimmt', (
    tester,
  ) async {
    setting.enabled = false;
    await pumpScreen(tester);
    expect(switchValue(tester), isFalse);

    await tester.tap(weightSwitch());
    await tester.runAsync(() => sync.run());
    await tester.pumpAndSettle();

    expect(setting.enabled, isTrue);
    expect(switchValue(tester), isTrue);
    expect(health.healthAuthorizationRequests, 1);
    expect(flag.requested, isTrue);
    expect(find.textContaining('Startet, sobald Gainer'), findsNothing);
    final checkIns = await tester.runAsync(body.read);
    expect(checkIns!.checkIns.single.value.weightKg, 80.4);
  });
}
