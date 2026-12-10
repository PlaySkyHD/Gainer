import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/insights/observed_expenditure_source.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/observed_expenditure.dart';
import 'package:gainer_mobile/domain/models/nutrition/recalculation_hint.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../../support/contract_fixture.dart';
import '../../support/personal_data_support.dart';
import '../core/real_fonts.dart';
import '../training/training_test_support.dart';

const _accountId = '00000000-0000-4000-8000-000000000418';

/// Körperziel-ID aus Fall 4 der Fixture `energy-derivation-record.json`.
const _goalId = '3f6c2a10-8a51-4d0a-9d2e-6a1f0c7b5e21';

/// Die Zielphase beginnt am 01.12., geprüft wird am 29.12. (28 Tage).
final _start = DateTime(2026, 12, 1, 12);
final _today = DateTime(2026, 12, 29, 12);

class _Harness {
  _Harness(this.viewModel, this.repository, this.feature);

  final NutritionViewModel viewModel;
  final NutritionRepository repository;
  final EnergyCalculatorFeature feature;
}

/// Ernährung mit Körperziel „Aufbau“ und einer Zielphase vom 01.12.; mit
/// [calculated] aus Fall 4 des Rechners, sonst manuell. Gezeigt wird
/// [localDate] am 29.12.
Future<_Harness> _pump(
  WidgetTester tester, {
  bool calculated = true,
  String localDate = '2026-12-29',
  double textScale = 1,
  Brightness brightness = Brightness.light,
  double width = 390,
  double height = 844,
  Future<ObservedExpenditure> Function()? observed,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final store = LocalSyncStore(database: database, accountId: _accountId);
  var now = _start;
  var next = 100;
  String id() =>
      '00000000-0000-4000-8000-${(next++).toString().padLeft(12, '0')}';
  final goalIds = [_goalId];
  final repository = NutritionRepository(
    store: store,
    ids: id,
    clock: () => now,
    scheduleProjection: () async => TrainingScheduleProjection(
      schedule: null,
      plans: const [],
      workouts: const [],
      today: LocalDay.of(now),
    ),
  );
  final body = BodyRepository(
    store: store,
    ids: () => goalIds.isEmpty ? id() : goalIds.removeAt(0),
    clock: () => now,
  );
  await body.activateGoal(
    kind: BodyGoalKind.bulk,
    startWeightKg: 80.5,
    targetWeightKg: 85,
    startDate: '2026-11-01',
    targetDate: '2027-03-31',
  );
  await _saveTarget(repository, calculated: calculated);
  now = _today;
  final personalData = personalDataFor(store, now: _today);
  addTearDown(personalData.dispose);
  final feature = EnergyCalculatorFeature(
    nutrition: repository,
    body: body,
    personalData: personalData,
    observed: observed == null
        ? null
        : ObservedExpenditureSource(load: observed, clock: () => now),
  );
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: localDate,
    energyCalculator: feature,
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      brightness: brightness,
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(viewModel, repository, feature);
}

const _training = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 3138,
  proteinGrams: 161,
  carbohydrateGrams: 452,
  fatGrams: 76,
);
const _rest = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2730,
  proteinGrams: 161,
  carbohydrateGrams: 350,
  fatGrams: 76,
);

Future<void> _saveTarget(
  NutritionRepository repository, {
  required bool calculated,
}) {
  if (!calculated) {
    return repository.saveTargets(
      training: _training,
      restDay: _rest,
      saltGrams: null,
      fiberGrams: null,
    );
  }
  final testCase = loadFixtureCases('energy-derivation-record.json')
      .singleWhere((item) => item['name'] == 'genau-aufbau-unveraendert');
  return repository.saveCalculatedTargets(
    training: _training,
    restDay: _rest,
    saltGrams: null,
    fiberGrams: null,
    calculation: NutritionTargetCalculation(
      algorithmVersion: 'kcal-calc-v1',
      reason: testCase['reasonText']! as String,
      derivation: testCase['expected']! as Map<String, Object?>,
      bodyGoalId: _goalId,
    ),
  );
}

final _hint = find.byKey(const ValueKey('nutrition-recalculation-hint'));
final _rateMiss = find.byKey(const ValueKey('nutrition-rate-miss-hint'));
final _apply = find.byKey(const ValueKey('nutrition-rate-miss-apply'));

/// Trend +0,12 und Vorwoche +0,10 kg/Woche bei erwarteten +0,33: verfehlt.
ObservedExpenditureWindow _window(String through, double trend) =>
    ObservedExpenditureWindow(
      algorithmVersion: 'tdee-observed-v1',
      windowFrom: '2026-12-01',
      windowThrough: through,
      completeDays: 26,
      weighIns: 24,
      trendKgPerWeek: trend,
      observedTdeeKcal: 2566,
      formulaTdeeKcal: 2587,
      observedWeight: 0.69,
    );

Future<ObservedExpenditure> _missed() async => ObservedExpenditure(
  current: _window('2026-12-28', 0.12),
  previousWeek: _window('2026-12-21', 0.10),
);
final _dismiss = find.byKey(const ValueKey('nutrition-recalculation-dismiss'));

Finder _page() => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

void main() {
  testWidgets('nach 28 Tagen steht der Hinweis unter der Ziel-Karte', (
    tester,
  ) async {
    await _pump(tester);

    expect(_hint, findsOneWidget);
    expect(
      find.descendant(
        of: _hint,
        matching: find.text('Kalorienziel neu berechnen?'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _hint,
        matching: find.text('Letzte Berechnung vor 4 Wochen.'),
      ),
      findsOneWidget,
    );
    // Unter der Karte, nicht in ihr.
    final card = find.byKey(const ValueKey('nutrition-target-card'));
    expect(find.descendant(of: card, matching: _hint), findsNothing);
    expect(
      tester.getTopLeft(_hint).dy,
      greaterThan(tester.getBottomLeft(card).dy),
    );
  });

  testWidgets('Umschalten des Aktivitätsausgleichs zählt das Alter weiter', (
    tester,
  ) async {
    final harness = await _pump(tester);

    // Nur der Schalter ändert sich: ab heute gilt eine neue Version mit
    // derselben Herleitung, die Berechnung bleibt vom 01.12.
    await harness.repository.saveTargets(
      training: _training,
      restDay: _rest,
      saltGrams: null,
      fiberGrams: null,
      activityAdjustment: true,
    );
    final versions = (await harness.repository.readDays(
      '2026-12-29',
      '2026-12-29',
    )).targets!.versions;
    expect(versions, hasLength(2));
    expect(versions.last.effectiveFrom, '2026-12-29');
    expect(versions.last.isCalculated, isTrue);

    final hint = await harness.feature.readRecalculationHint();
    expect(hint?.reason, RecalculationReason.age);
    expect(hint?.ageDays, 28);
    await harness.viewModel.load();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: _hint,
        matching: find.text('Letzte Berechnung vor 4 Wochen.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('„Ausblenden“ gilt nach dem Umschalten des Ausgleichs weiter', (
    tester,
  ) async {
    final harness = await _pump(tester);
    await tester.tap(_dismiss);
    await tester.pump();
    await finishConfirmation(tester);

    // Umschalten legt eine neue Version an, setzt aber die Zielphase fort.
    await harness.repository.saveTargets(
      training: _training,
      restDay: _rest,
      saltGrams: null,
      fiberGrams: null,
      activityAdjustment: true,
    );

    expect(await harness.feature.readRecalculationHint(), isNull);
    await harness.viewModel.load();
    await tester.pumpAndSettle();
    expect(_hint, findsNothing);
  });

  testWidgets('ein manuelles Ziel zeigt keinen Hinweis', (tester) async {
    await _pump(tester, calculated: false);

    expect(find.byKey(const ValueKey('nutrition-target-card')), findsOne);
    expect(_hint, findsNothing);
  });

  testWidgets('an einem anderen Tag als heute steht kein Hinweis', (
    tester,
  ) async {
    await _pump(tester, localDate: '2026-12-28');

    expect(find.byKey(const ValueKey('nutrition-target-card')), findsOne);
    expect(_hint, findsNothing);
  });

  testWidgets('Antippen öffnet den Rechner als Neuberechnung', (tester) async {
    await _pump(tester);

    await tester.tap(_hint);
    await tester.pumpAndSettle();

    expect(find.byType(EnergyCalculatorSheet), findsOneWidget);
    final sheet = tester.widget<EnergyCalculatorSheet>(
      find.byType(EnergyCalculatorSheet),
    );
    expect(sheet.recalculation?.targetVersionId, isNotNull);
  });

  testWidgets('„Ausblenden“ bestätigt und blendet 14 Tage aus, auch nach '
      'erneutem Öffnen', (tester) async {
    final harness = await _pump(tester);

    await tester.tap(_dismiss);
    await tester.pump();

    expect(_hint, findsNothing);
    expect(find.text('Hinweis für 14 Tage ausgeblendet.'), findsOneWidget);
    await finishConfirmation(tester);
    final snooze = await harness.repository.preferences
        .readRecalculationSnooze();
    expect(snooze?.until, '2027-01-12');
    expect(snooze?.accountId, _accountId);

    // Ein neuer Stand des Tabs liest das Ausblenden mit.
    await harness.viewModel.load();
    await tester.pumpAndSettle();
    expect(_hint, findsNothing);
    expect(await harness.feature.readRecalculationHint(), isNull);
  });

  for (final scale in const [1.3, 2.0]) {
    testWidgets(
      'Textgröße $scale: Hinweis und „Ausblenden“ laufen nicht über',
      (tester) async {
        await _pump(tester, textScale: scale);

        for (final row in [_hint, _dismiss]) {
          await tester.scrollUntilVisible(row, 120, scrollable: _page());
          expect(row, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  group('Rate verfehlt', () {
    testWidgets('nennt Grund und Frage und bietet „Anpassen“', (tester) async {
      await _pump(tester, observed: _missed);

      expect(_hint, findsNothing);
      expect(
        find.descendant(
          of: _rateMiss,
          matching: find.text('Ziel um +160 kcal anheben?'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _rateMiss,
          matching: find.text(
            'Gewicht steigt langsamer als geplant (+0,12 statt +0,33 '
            'kg/Woche).',
          ),
        ),
        findsOneWidget,
      );
      expect(_apply, findsOneWidget);
      expect(_dismiss, findsOneWidget);
    });

    testWidgets('„Anpassen“ legt eine berechnete Zielphase ab heute an', (
      tester,
    ) async {
      final harness = await _pump(tester, observed: _missed);

      await tester.scrollUntilVisible(_apply, 120, scrollable: _page());
      // Der Kalorienbogen (R5 D.1) ist höher; ganz ins Bild holen.
      await tester.ensureVisible(_apply);
      await tester.pumpAndSettle();
      await tester.tap(_apply);
      await tester.pump();
      await tester.pump();

      expect(find.text('Ziel um +160 kcal angepasst.'), findsOneWidget);
      await finishConfirmation(tester);
      final target = (await harness.repository.currentTargets())!;
      expect(target.isCalculated, isTrue);
      expect(target.effectiveFrom, '2026-12-29');
      expect(target.kilocalories, 3138 + 160);
      expect(target.restDay!.kilocalories, 2730 + 160);
      expect(target.reason, endsWith('· angepasst nach Verlauf +160'));
      final record = EnergyDerivationRecord.fromJson(target.derivation!);
      expect(record.observedAdjustments.single.deltaKcal, 160);
      expect(record.observedAdjustments.single.date, '2026-12-29');
      expect(record.formula.results.total.adjustmentKcal, 259);
      // Die neue Zielphase ist jung, der Hinweis verschwindet.
      expect(_rateMiss, findsNothing);
    });

    testWidgets('„Anpassen“ nach geänderter Zielphase prüft neu', (
      tester,
    ) async {
      final harness = await _pump(tester, observed: _missed);
      await tester.scrollUntilVisible(_apply, 120, scrollable: _page());
      // Der Kalorienbogen (R5 D.1) ist höher; ganz ins Bild holen.
      await tester.ensureVisible(_apply);
      await tester.pumpAndSettle();

      // Die Zielphase von heute wird ersetzt, bevor „Anpassen“ greift.
      await harness.repository.saveTargets(
        training: const NutritionDayTarget(
          inputMode: NutritionTargetInputMode.grams,
          kilocalories: 3000,
          proteinGrams: 161,
          carbohydrateGrams: 418,
          fatGrams: 76,
        ),
        restDay: null,
        saltGrams: null,
        fiberGrams: null,
      );
      await tester.tap(_apply, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('Ziel um +160 kcal angepasst.'), findsNothing);
      expect(_rateMiss, findsNothing);
      expect(_hint, findsNothing);
      expect(
        (await harness.repository.currentTargets())!.isCalculated,
        isFalse,
      );
    });

    testWidgets('eine hängende Schätzung gibt nach der Wartezeit auf', (
      tester,
    ) async {
      final pending = Completer<ObservedExpenditure>();
      await _pump(tester, observed: () => pending.future);
      await tester.pump(ObservedExpenditureSource.defaultTimeout);
      await tester.pumpAndSettle();

      expect(_hint, findsOneWidget);
      expect(_rateMiss, findsNothing);
    });

    testWidgets('offline bleibt der übliche Hinweis, ohne Fehlermeldung', (
      tester,
    ) async {
      await _pump(
        tester,
        observed: () async => throw const SocketException('offline'),
      );

      expect(_rateMiss, findsNothing);
      expect(_hint, findsOneWidget);
      expect(find.textContaining('Fehler'), findsNothing);
    });

    for (final scale in const [1.3, 2.0]) {
      testWidgets('Textgröße $scale: kein Überlauf', (tester) async {
        await _pump(tester, textScale: scale, observed: _missed);

        for (final row in [_rateMiss, _apply, _dismiss]) {
          await tester.scrollUntilVisible(row, 120, scrollable: _page());
          expect(row, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }

    for (final brightness in Brightness.values) {
      testWidgets('Rate verfehlt ${brightness.name}', (tester) async {
        await _pump(
          tester,
          brightness: brightness,
          height: 700,
          observed: _missed,
        );

        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(NutritionScreen),
          matchesGoldenFile(
            'goldens/nutrition_rate_miss_hint_${brightness.name}.png',
          ),
        );
      }, tags: ['golden']);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('Hinweis ${brightness.name}', (tester) async {
      await _pump(tester, brightness: brightness, height: 640);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(NutritionScreen),
        matchesGoldenFile(
          'goldens/nutrition_recalculation_hint_${brightness.name}.png',
        ),
      );
    }, tags: ['golden']);
  }

  // Muss die letzte Gruppe bleiben: Die echten Schriften gelten ab hier für
  // den Rest der Datei, die Goldens darüber brauchen die Testschrift.
  group('mit echten Schriften auf 320 pt', () {
    setUpAll(loadGainerFonts);

    // Kennungen dürfen ab 1,5 zweizeilig werden: 1,3 liegt darunter, 1,5 an
    // der Schwelle. Die Anzeige „+160 kcal“ ist ab 1,3 gekappt.
    for (final scale in const [1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale: Hinweise laufen nicht über', (
        tester,
      ) async {
        await _pump(tester, textScale: scale, width: 320, height: 568);
        for (final row in [_hint, _dismiss]) {
          await tester.scrollUntilVisible(row, 120, scrollable: _page());
          expect(row, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('Textgröße $scale: „Rate verfehlt“ läuft nicht über', (
        tester,
      ) async {
        await _pump(
          tester,
          textScale: scale,
          width: 320,
          height: 568,
          observed: _missed,
        );
        for (final row in [
          _rateMiss,
          find.byKey(const ValueKey('nutrition-rate-miss-delta')),
          _apply,
          _dismiss,
        ]) {
          await tester.scrollUntilVisible(row, 120, scrollable: _page());
          expect(row, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
