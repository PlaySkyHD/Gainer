import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_measurement_repository.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_measurement_imports.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_waist_sync.dart';
import 'package:gainer_mobile/data/repositories/health/health_weight_sync.dart';
import 'package:gainer_mobile/data/repositories/health/waist_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_screen.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_view_model.dart';

import '../../support/fake_health_platform.dart';
import '../core/real_fonts.dart';
import '../training/training_test_support.dart';

const _account = '00000000-0000-4000-8000-000000001217';
final _now = DateTime(2026, 12, 12, 12);

/// Schalter, dessen Stand sich nicht lesen lässt.
class _UnreadableSetting extends MemoryHealthWeightAutoImportSetting {
  @override
  Future<bool> isEnabled() => Future.error(StateError('locked'));
}

/// Abschnitt „Taille“ unter „Mehr → Apple Health“.
void main() {
  setUpAll(loadGainerFonts);

  late FakeHealthPlatform health;
  late MemoryHealthWeightAutoImportSetting setting;
  late MemoryHealthWaistDeleteSetting deleteSetting;

  setUp(() {
    health = FakeHealthPlatform();
    setting = MemoryHealthWeightAutoImportSetting();
    deleteSetting = MemoryHealthWaistDeleteSetting();
  });

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool withImports = true,
  }) async {
    tester.view.physicalSize = const Size(375, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: _account);
    final body = BodyRepository(store: store, clock: () => _now);
    final measurements = BodyMeasurementRepository(
      store: store,
      ids: body.ids,
      clock: body.clock,
    );
    final authorization = HealthAuthorization(platform: health);
    final imports = HealthMeasurementImports(
      weight: HealthWeightSync(
        platform: health,
        body: body,
        authorization: authorization,
        setting: MemoryHealthWeightAutoImportSetting(),
        clock: () => _now,
      ),
      waist: HealthWaistSync(
        platform: health,
        measurements: measurements,
        authorization: authorization,
        setting: setting,
        clock: () => _now,
      ),
      waistHealth: WaistHealthCoordinator(
        platform: health,
        accountId: _account,
        authorization: authorization,
        measurements: measurements,
        deleteSetting: deleteSetting,
        clock: () => _now,
      ),
    );
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: HealthReviewScreen(
          viewModel: HealthReviewViewModel(
            HealthReviewCoordinator(
              store: store,
              bodyRepository: body,
              platform: health,
              authorization: authorization,
              accountId: _account,
              currentSessionIdentity: () => const HealthSessionIdentity(
                accountId: _account,
                generation: 1,
              ),
              clock: () => _now,
            ),
            trainingPreferences: TrainingPreferences(store: store),
          ),
          measurementImports: withImports ? imports : null,
          clock: () => _now,
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  final waistRow = find.byKey(const ValueKey('health-waist-auto-import'));
  final deleteRow = find.byKey(const ValueKey('health-waist-delete'));
  final waistSwitch = find.descendant(
    of: waistRow,
    matching: find.byType(GainerSwitch),
  );
  GainerSwitch switchOf(WidgetTester tester) =>
      tester.widget<GainerSwitch>(waistSwitch);

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('steht direkt unter dem Gewicht, ohne Überlauf '
        '(Textgröße $scale)', (tester) async {
      deleteSetting.choice = HealthWaistDelete.delete;
      await pump(tester, textScale: scale);

      expect(
        tester.getTopLeft(waistRow).dy,
        greaterThan(
          tester
              .getTopLeft(
                find.byKey(const ValueKey('health-weight-auto-import')),
              )
              .dy,
        ),
      );
      expect(
        tester.getTopLeft(deleteRow).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('health-from'))).dy,
        ),
      );
      expect(switchOf(tester).value, isTrue);
      expect(
        find.textContaining('eine eingetragene Taille bleibt'),
        findsOneWidget,
      );
      expect(health.healthAuthorizationRequests, 0);

      await tester.tap(deleteRow);
      await tester.pumpAndSettle();
      expect(find.text('Nachfragen').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Schalter und Auswahl werden gespeichert, VoiceOver liest den '
      'Wert mit', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);

    await tester.tap(waistSwitch);
    await tester.pumpAndSettle();
    expect(setting.enabled, isFalse);
    expect(switchOf(tester).value, isFalse);

    expect(
      find.bySemanticsLabel(RegExp(r'Beim Löschen\s+Nachfragen')),
      findsOneWidget,
    );
    for (final (label, choice) in const [
      ('Auch in Apple Health löschen', HealthWaistDelete.delete),
      ('Nur in Gainer löschen', HealthWaistDelete.keep),
      ('Nachfragen', HealthWaistDelete.ask),
    ]) {
      await tester.tap(deleteRow);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(deleteSetting.choice, choice);
      expect(
        find.descendant(of: deleteRow, matching: find.text(label)),
        findsOneWidget,
      );
    }
    semantics.dispose();
  });

  testWidgets('unlesbarer Stand deaktiviert den Schalter', (tester) async {
    setting = _UnreadableSetting();
    await pump(tester);
    expect(switchOf(tester).onChanged, isNull);
  });

  testWidgets('ohne Apple Health oder Konto fehlt der Abschnitt', (
    tester,
  ) async {
    await pump(tester, withImports: false);
    expect(find.text('Taille'), findsNothing);
    expect(waistRow, findsNothing);

    health.available = false;
    await pump(tester);
    expect(find.text('Taille'), findsNothing);
    expect(waistRow, findsNothing);
  });
}
