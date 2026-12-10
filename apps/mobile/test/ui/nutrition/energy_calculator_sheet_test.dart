import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/insights/observed_expenditure_source.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/observed_expenditure.dart';
import 'package:gainer_mobile/domain/models/nutrition/recalculation_hint.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_labels.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_derivation_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_session_sheet.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';

import '../../support/contract_fixture.dart';
import '../../support/personal_data_support.dart';
import '../core/kennung_finder.dart';
import '../training/training_test_support.dart';

const _accountId = '00000000-0000-4000-8000-000000000416';

/// Körperziel-ID aus Fall 4 der Fixture `energy-derivation-record.json`.
const _goalId = '3f6c2a10-8a51-4d0a-9d2e-6a1f0c7b5e21';

/// Mittags, damit die Zeitzone des Testrechners keinen Tag verschiebt.
final _now = DateTime(2026, 11, 30, 12);

/// Fall 4 aus #414 mit synthetischen Werten: Mann, 22 Jahre, 180,9 cm.
const _adult = UserProfile(
  birthDate: '2004-03-10',
  heightCm: 180.9,
  sex: ProfileSex.male,
);

class _Harness {
  _Harness(
    this.database,
    this.store,
    this.nutrition,
    this.body,
    this.personalData,
  );

  final LocalDatabase database;
  final LocalSyncStore store;
  final _FailableNutrition nutrition;
  final BodyRepository body;
  final PersonalData personalData;
  bool? adopted;

  /// Beobachteter Gesamtumsatz vom Server; null wie ohne Online-Sitzung.
  Future<ObservedExpenditure> Function()? observed;

  late final EnergyCalculatorFeature feature = EnergyCalculatorFeature(
    nutrition: nutrition,
    body: body,
    personalData: personalData,
    observed: switch (observed) {
      final load? => ObservedExpenditureSource(load: load, clock: () => _now),
      null => null,
    },
  );

  Future<NutritionTargetVersion?> current(WidgetTester tester) =>
      tester.runAsync<NutritionTargetVersion?>(nutrition.currentTargets);
}

/// Ernährungsspeicher, dessen Übernahme sich auf Wunsch nicht sichern lässt.
class _FailableNutrition extends NutritionRepository {
  _FailableNutrition({required super.store, super.ids, super.clock});

  static const message = 'Die Zielphase ließ sich nicht sichern.';

  bool failSaving = false;

  @override
  Future<void> saveCalculatedTargets({
    required NutritionDayTarget training,
    required NutritionDayTarget? restDay,
    required double? saltGrams,
    required double? fiberGrams,
    required NutritionTargetCalculation calculation,
  }) async {
    if (failSaving) throw const NutritionSaveException(message);
    await super.saveCalculatedTargets(
      training: training,
      restDay: restDay,
      saltGrams: saltGrams,
      fiberGrams: fiberGrams,
      calculation: calculation,
    );
  }
}

/// Trainingstage im November: zwei pro Woche.
const _twicePerWeek = [3, 6, 10, 13, 17, 20, 24, 27];

/// Speicher mit Körperziel „Aufbau“, Check-in, Profil und je einem Training à
/// 75 min an [workoutDays] (Vorschlag ohne Angabe: 2× pro Woche).
Future<_Harness> _setUp(
  WidgetTester tester, {
  UserProfile? profile = _adult,
  double? weightKg = 80.47,
  BodyGoalKind? goal = BodyGoalKind.bulk,
  List<int> workoutDays = _twicePerWeek,
}) async {
  // Datenbank und „Persönliche Daten“ entstehen außerhalb der Fake-Zeit wie
  // in den Cardio-Tests; sonst warten ihre Futures auf eine Zone, die nie
  // weiterläuft.
  final harness = (await tester.runAsync(() async {
    final database = LocalDatabase(NativeDatabase.memory());
    final store = LocalSyncStore(database: database, accountId: _accountId);
    var next = 100;
    String id() =>
        '00000000-0000-4000-8000-${(next++).toString().padLeft(12, '0')}';
    final goalIds = [_goalId];
    final body = BodyRepository(
      store: store,
      ids: () => goalIds.isEmpty ? id() : goalIds.removeAt(0),
      clock: () => _now,
    );
    final created = _Harness(
      database,
      store,
      _FailableNutrition(store: store, ids: id, clock: () => _now),
      body,
      personalDataFor(store, now: _now),
    );
    await _seed(
      created,
      id,
      profile: profile,
      weightKg: weightKg,
      goal: goal,
      workoutDays: workoutDays,
    );
    return created;
  }))!;
  addTearDown(() => tester.runAsync(harness.database.close));
  addTearDown(() => tester.runAsync(harness.personalData.dispose));
  return harness;
}

Future<void> _seed(
  _Harness harness,
  String Function() id, {
  required UserProfile? profile,
  required double? weightKg,
  required BodyGoalKind? goal,
  required List<int> workoutDays,
}) async {
  final body = harness.body;
  {
    if (goal != null) {
      await body.activateGoal(
        kind: goal,
        startWeightKg: 80.5,
        targetWeightKg: 85,
        startDate: '2026-11-01',
        targetDate: '2027-03-31',
      );
    }
    if (weightKg != null) {
      await body.saveCheckIn(
        DailyCheckInInput(localDate: '2026-11-29', weightKg: weightKg),
      );
    }
    for (final day in workoutDays) {
      await _saveWorkout(harness.store, id, day);
    }
    if (profile != null) await saveProfileValues(harness.personalData, profile);
  }
}

/// Lässt Datenbankarbeit laufen, bis kein Ladeindikator mehr dreht. Laden
/// und Speichern brauchen mehrere echte Runden der Event-Loop.
Future<void> _settle(WidgetTester tester) async {
  for (var round = 0; round < 80; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
    final busy = find.byType(CupertinoActivityIndicator).evaluate().isNotEmpty;
    if (round >= 5 && !busy) break;
  }
  await tester.pumpAndSettle();
}

Future<void> _saveWorkout(LocalSyncStore store, String Function() id, int day) {
  final workoutId = id();
  final started = DateTime.utc(2026, 11, day, 12);
  final body = Workout(
    workoutId: workoutId,
    title: 'Training',
    startedAtUtc: started,
    endedAtUtc: started.add(const Duration(minutes: 75)),
    previousValueSource: PreviousValueSource.exercise,
  ).toJson();
  return store.commitMutation(
    MutationDraft(
      mutationId: id(),
      aggregateType: 'workout',
      aggregateId: workoutId,
      operation: LocalMutationOperation.create,
      baseVersion: 0,
      body: body,
      envelope: localEnvelope(aggregateId: workoutId, workingCopy: body),
      createdAtUtc: started,
    ),
  );
}

void _size(WidgetTester tester, {double height = 844}) {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Hinweis zur Neuberechnung; der Rechner nutzt nur, dass es einen gibt.
const _hint = RecalculationHint(
  reason: RecalculationReason.age,
  targetVersionId: 'aktuelle-zielphase',
  phaseVersionId: 'aktuelle-zielphase',
  previousKcal: 2788,
  ageDays: 30,
  goalKey: 'koerperziel',
);

/// Speichert Fall 4 als heutige berechnete Zielphase mit dem Hauptziel
/// [kilocalories]; Bezug der Begrenzung einer Neuberechnung.
Future<void> _saveCurrent(
  WidgetTester tester,
  _Harness harness, {
  required double kilocalories,
}) => tester.runAsync(
  () => harness.nutrition.saveCalculatedTargets(
    training: NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: kilocalories,
      proteinGrams: 161,
      carbohydrateGrams: 400,
      fatGrams: 76,
    ),
    restDay: const NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2400,
      proteinGrams: 161,
      carbohydrateGrams: 300,
      fatGrams: 76,
    ),
    saltGrams: null,
    fiberGrams: null,
    calculation: _savedCase4(),
  ),
);

/// Öffnet den Rechner wie aus dem Körperziel heraus, mit [recalculation]
/// wie aus dem Hinweis zur Neuberechnung.
Future<void> _open(
  WidgetTester tester,
  _Harness harness, {
  double textScale = 1,
  RecalculationHint? recalculation,
}) async {
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      home: CupertinoPageScaffold(
        child: Builder(
          builder: (context) => Center(
            child: CupertinoButton(
              key: const ValueKey('open'),
              onPressed: () => showEnergyCalculatorSheet(
                context,
                feature: harness.feature,
                recalculation: recalculation,
              ).then((value) => harness.adopted = value),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await _settle(tester);
}

Finder _list() => find
    .descendant(
      of: find.byKey(const ValueKey('energy-calculator-list')),
      matching: find.byType(Scrollable),
    )
    .first;

/// Sucht [finder] erst abwärts, dann aufwärts und holt ihn ins Bild. Die
/// Liste baut Zeilen außerhalb des Bildes nicht.
Future<void> _show(WidgetTester tester, Finder finder) async {
  for (final step in const [-200.0, 200.0]) {
    for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
      await tester.drag(_list(), Offset(0, step));
      await tester.pump();
    }
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// Scrollt ans Ende der Liste, um dort Fehlendes zu prüfen.
Future<void> _toEnd(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.drag(_list(), const Offset(0, -600));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Text des Eingabefelds [key], vorher ins Bild geholt.
Future<String> _textOf(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await _show(tester, finder);
  return tester.widget<CupertinoTextField>(finder).controller!.text;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await _show(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(ValueKey(key));
  await _show(tester, finder);
  await tester.enterText(finder, text);
  await tester.pumpAndSettle();
}

/// Text in der Zeile [key], z. B. „2.730 kcal“ im Ziel Ruhetag.
Future<void> _expectRow(WidgetTester tester, String key, String text) async {
  final row = find.byKey(ValueKey(key));
  await _show(tester, row);
  expect(
    find.descendant(of: row, matching: find.text(text)),
    findsOneWidget,
    reason: key,
  );
}

Future<void> _adopt(WidgetTester tester) async {
  await _tap(tester, 'energy-adopt');
  await _settle(tester);
}

/// Wie in der App: über die Zeile [row] zu „Persönliche Daten“, dort die
/// Felder [fields] aus [values] speichern und zurück zum Rechner. Die Seite hat
/// Abläufe in der Testzone begonnen, also speichert auch der Test dort und
/// lässt Testzone und Datenbank abwechselnd laufen.
Future<void> _saveOnProfilePage(
  WidgetTester tester,
  Finder row,
  PersonalData personalData,
  UserProfile values,
  Set<UserProfileField> fields,
) async {
  await _show(tester, row);
  await tester.tap(row);
  await _settle(tester);
  expect(find.byType(PersonalDataScreen), findsOne);

  final saving = personalData.save(values, fields);
  bool saved() => fields.every(
    (field) =>
        personalData.state.value.values.valueOf(field) == values.valueOf(field),
  );
  for (var i = 0; i < 80 && !saved(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
  await saving;
  Navigator.of(tester.element(find.byType(PersonalDataScreen))).pop();
  await _settle(tester);
}

/// Stellt die Gewichtseinheit des Kontos über die Zeile „Größe“ um.
Future<void> _switchUnit(
  WidgetTester tester,
  _Harness harness,
  WeightUnit unit,
) => _saveOnProfilePage(
  tester,
  find.text('Größe'),
  harness.personalData,
  UserProfile(weightUnit: unit),
  {UserProfileField.weightUnit},
);

/// Ändert die Größe im Profil; sie geht in die Rechnung ein.
Future<void> _changeHeight(WidgetTester tester, _Harness harness) =>
    _saveOnProfilePage(
      tester,
      find.text('Größe'),
      harness.personalData,
      const UserProfile(heightCm: 190),
      {UserProfileField.heightCm},
    );

Map<String, Object?> _fixtureCase(String name) =>
    loadFixtureCases('energy-derivation-record.json')
        .singleWhere((item) => item['name'] == name);

ObservedExpenditure _observedWith({
  int? observedKcal = 2566,
  int completeDays = 26,
  List<String> reasons = const [],
}) {
  ObservedExpenditureWindow window(String through) => ObservedExpenditureWindow(
    algorithmVersion: 'tdee-observed-v1',
    windowFrom: '2026-11-02',
    windowThrough: through,
    completeDays: completeDays,
    weighIns: 24,
    trendKgPerWeek: 0.31,
    observedTdeeKcal: observedKcal,
    formulaTdeeKcal: 2587,
    observedWeight: observedKcal == null ? null : 0.69,
    reasons: reasons,
  );
  return ObservedExpenditure(
    current: window('2026-11-29'),
    previousWeek: window('2026-11-22'),
  );
}

void main() {
  group('Beobachteter Gesamtumsatz', () {
    testWidgets('mischt und zeigt Beobachtet, Gesamtumsatz und Formel', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester)
        ..observed = () async => _observedWith();
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _expectRow(tester, 'energy-result-observed', '2.566 kcal');
      await _expectRow(
        tester,
        'energy-result-observed',
        '28 Tage, 26 vollständig, 24 Wiegungen',
      );
      await _expectRow(tester, 'energy-result-tdee', '2.573 kcal');
      await _expectRow(tester, 'energy-result-formula', '2.587 kcal');
      await _expectRow(tester, 'energy-result-rest-day', '2.713 kcal');
      await _expectRow(tester, 'energy-result-training-day', '3.121 kcal');

      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      expect(saved.kilocalories, 3121);
      expect(saved.restDay?.kilocalories, 2713);
      final derivation = saved.derivation!;
      final results = derivation['results']! as Map<String, Object?>;
      expect(results['tdeeSource'], 'blended');
      expect(results['formulaTdeeKcal'], 2587);
      expect(
        (derivation['formulaResults']! as Map<String, Object?>)['tdeeKcal'],
        2587,
      );
      expect(
        (derivation['observed']! as Map<String, Object?>)['observedTdeeKcal'],
        2566,
      );
      expect(saved.reason, endsWith('· Verlauf 2.566 kcal (Anteil 69 %)'));
    });

    testWidgets('zu wenige Tage: Grund statt Wert, gerechnet mit der Formel', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester)
        ..observed = () async => _observedWith(
          observedKcal: null,
          completeDays: 11,
          reasons: const ['notEnoughCompleteDays'],
        );
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _expectRow(
        tester,
        'energy-result-observed',
        'Noch zu wenige vollständige Tage (11 von 14)',
      );
      await _expectRow(tester, 'energy-result-tdee', '2.587 kcal');
      expect(find.byKey(const ValueKey('energy-result-formula')), findsNothing);
    });

    testWidgets('offline: keine Zeile und keine Fehlermeldung', (tester) async {
      _size(tester);
      final harness = await _setUp(tester)
        ..observed = () async => throw StateError('offline');
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _expectRow(tester, 'energy-result-tdee', '2.587 kcal');
      expect(
        find.byKey(const ValueKey('energy-result-observed')),
        findsNothing,
      );
      expect(find.byType(GainerErrorText), findsNothing);
    });

    for (final scale in const [1.3, 2.0]) {
      testWidgets('Textgröße $scale: Ergebnis ohne Überlauf', (tester) async {
        _size(tester);
        final harness = await _setUp(tester)
          ..observed = () async => _observedWith();
        await _open(tester, harness, textScale: scale);
        await _tap(tester, 'energy-daily-sedentary');

        for (final key in const [
          'energy-result-observed',
          'energy-result-tdee',
          'energy-result-formula',
        ]) {
          await _show(tester, find.byKey(ValueKey(key)));
          expect(find.byKey(ValueKey(key)), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Fall 4 aus #414', () {
    testWidgets('ergibt 2.730/3.138 kcal und speichert die Zielphase', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);

      // Ohne Schritte keine erfundene Alltagsstufe: Es fehlt noch eine Wahl.
      expect(await _textOf(tester, 'energy-weight'), '80,47');
      final noSteps = find.textContaining('Zu wenige Tage mit Schritten');
      await _show(tester, noSteps);
      expect(noSteps, findsOne);
      final session = find.textContaining(
        '8 Krafttrainings in 4 Wochen, Ø 75 min',
      );
      await _show(tester, session);
      expect(session, findsOne);
      await _show(tester, find.byKey(const ValueKey('energy-result-missing')));
      await _tap(tester, 'energy-daily-sedentary');

      await _expectRow(tester, 'energy-result-rest-day', '2.730 kcal');
      await _expectRow(tester, 'energy-result-training-day', '3.138 kcal');
      await _expectRow(tester, 'energy-result-tdee', '2.587 kcal');
      final adjustment = find.text('+10 % · +259 kcal');
      await _show(tester, adjustment);
      expect(adjustment, findsOne);
      await _show(
        tester,
        find.byKey(const ValueKey('energy-review-rest-fatG')),
      );
      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '3.138',
      );
      expect(await _textOf(tester, 'energy-review-rest-kilocalories'), '2.730');
      // „Übernehmen“ ist ein Titel über den Kennungen der Tage, keine
      // zweite Kennung direkt über „TRAININGSTAG“.
      expect(findKennung('Übernehmen'), findsNothing);
      expect(findKennung('Trainingstag'), findsOneWidget);
      final reviewTitle = tester.widget<Text>(find.text('Übernehmen'));
      expect(reviewTitle.style?.fontSize, GainerTypography.headline.fontSize);

      await _adopt(tester);

      expect(harness.adopted, isTrue);
      expect(find.byType(EnergyCalculatorSheet), findsNothing);
      expect(find.text('Kalorienziel ab heute: 3.138 / 2.730 kcal'), findsOne);
      final saved = (await harness.current(tester))!;
      expect(saved.origin, NutritionTargetVersion.calculatedOrigin);
      expect(saved.name, 'Berechnet');
      expect(saved.effectiveFrom, '2026-11-30');
      expect(saved.kilocalories, 3138);
      expect(saved.restDay?.kilocalories, 2730);
      expect(saved.restDay?.carbohydrateGrams, 350);
      expect(saved.inputMode, NutritionTargetInputMode.grams);
      expect(saved.saltGrams, isNull);
      expect(saved.fiberGrams, isNull);
      expect(saved.bodyGoalId, _goalId);
      expect(saved.algorithmVersion, 'kcal-calc-v1');
      final testCase = _fixtureCase('genau-aufbau-unveraendert');
      expect(saved.reason, testCase['reasonText']);
      // Dieselbe Herleitung wie die Fixture, die auch der Server baut.
      expect(
        jsonDecode(jsonEncode(saved.derivation)),
        equals(testCase['expected']),
      );
      await finishConfirmation(tester);
    });

    testWidgets('erneutes Öffnen zeigt die gespeicherten Eingaben', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');
      await _adopt(tester);
      await finishConfirmation(tester);

      await tester.tap(find.byKey(const ValueKey('open')));
      await _settle(tester);

      final sedentary = tester.widget<GainerListRow>(
        find.byKey(const ValueKey('energy-daily-sedentary')),
      );
      expect(sedentary.selected, isTrue);
      await _expectRow(tester, 'energy-result-rest-day', '2.730 kcal');
      await _expectRow(tester, 'energy-result-training-day', '3.138 kcal');
      await _show(tester, find.byKey(const ValueKey('energy-adopt')));
      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '3.138',
      );
    });

    testWidgets('die Herleitung zeigt dieselben Zahlen', (tester) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');
      await _adopt(tester);
      await finishConfirmation(tester);
      final saved = (await harness.current(tester))!;
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;

      await tester.pumpWidget(
        trainingTestApp(
          home: GainerSheetFrame(child: EnergyDerivationSheet(record: record)),
        ),
      );
      await tester.pumpAndSettle();

      Finder row(String key) => find.byKey(ValueKey(key));
      expect(
        find.descendant(
          of: row('energy-derivation-training-day'),
          matching: find.text('3.138 kcal'),
        ),
        findsOne,
      );
      expect(
        find.descendant(
          of: row('energy-derivation-rest-day'),
          matching: find.text('2.730 kcal'),
        ),
        findsOne,
      );
      final list = find
          .descendant(
            of: find.byKey(const ValueKey('energy-derivation-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final (key, text) in const [
        ('energy-result-rest-day', '2.730 kcal'),
        ('energy-result-training-day', '3.138 kcal'),
        ('energy-result-tdee', '2.587 kcal'),
      ]) {
        await tester.scrollUntilVisible(row(key), 120, scrollable: list);
        expect(
          find.descendant(of: row(key), matching: find.text(text)),
          findsOne,
        );
      }
      final adjustment = find.text('+10 % · +259 kcal');
      await tester.scrollUntilVisible(adjustment, 120, scrollable: list);
      expect(adjustment, findsOne);
    });
  });

  group('Körperfett aus der Waage', () {
    Future<_Harness> withBodyFat(
      WidgetTester tester, {
      required String localDate,
      required double percent,
    }) async {
      final harness = await _setUp(tester);
      await tester.runAsync(() async {
        if (localDate != '2026-11-29') {
          await harness.body.saveCheckIn(
            DailyCheckInInput(localDate: localDate, weightKg: 80.47),
          );
        }
        await harness.body.updateBodyComposition(
          localDate: localDate,
          bodyFatPercent: percent,
        );
      });
      return harness;
    }

    testWidgets('füllt das Körperfett aus dem Check-in vor und vermerkt es', (
      tester,
    ) async {
      _size(tester);
      final harness = await withBodyFat(
        tester,
        localDate: '2026-11-29',
        percent: 18.5,
      );
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      expect(await _textOf(tester, 'energy-body-fat'), '18,5');
      final footer = find.textContaining(
        'Gewicht und Körperfett aus dem Check-in vom 29. Nov.',
      );
      await _show(tester, footer);
      expect(footer, findsOne);
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      expect(record.inputOrigins.bodyFatPercent, EnergyValueOrigin.checkIn);
      expect(record.formula.inputs.person.bodyFatPercent, 18.5);
      await finishConfirmation(tester);
    });

    testWidgets('ein geleertes Feld rechnet ohne Körperfett', (tester) async {
      _size(tester);
      final harness = await withBodyFat(
        tester,
        localDate: '2026-11-29',
        percent: 18.5,
      );
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');
      await _enter(tester, 'energy-body-fat', '');
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      expect(record.inputOrigins.bodyFatPercent, isNull);
      expect(record.formula.inputs.person.bodyFatPercent, isNull);
      await finishConfirmation(tester);
    });

    testWidgets('ein Wert älter als 90 Tage wird nicht vorgefüllt', (
      tester,
    ) async {
      _size(tester);
      // Heute ist der 30.11.; der 2.9. liegt genau 90 Tage zurück.
      final harness = await withBodyFat(
        tester,
        localDate: '2026-09-01',
        percent: 18.5,
      );
      await _open(tester, harness);

      expect(await _textOf(tester, 'energy-body-fat'), '');
      expect(find.textContaining('Körperfett aus dem Check-in'), findsNothing);
    });
  });

  group('fehlende Daten', () {
    testWidgets('ohne Profil: Weg zu „Persönliche Daten“ statt Ergebnis', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester, profile: null);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _toEnd(tester);
      expect(find.byKey(const ValueKey('energy-result-missing')), findsOne);
      expect(
        find.byKey(const ValueKey('energy-result-rest-day')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('energy-adopt')), findsNothing);
      expect(find.textContaining('Profil'), findsWidgets);

      await _saveOnProfilePage(
        tester,
        find.byKey(const ValueKey('energy-profile-complete')),
        harness.personalData,
        _adult,
        {
          UserProfileField.birthDate,
          UserProfileField.heightCm,
          UserProfileField.sex,
        },
      );

      expect(
        find.byKey(const ValueKey('energy-profile-complete')),
        findsNothing,
      );
      await _expectRow(tester, 'energy-result-rest-day', '2.730 kcal');
    });

    testWidgets('unter 18: Hinweis statt Ergebnis', (tester) async {
      _size(tester);
      final harness = await _setUp(
        tester,
        profile: const UserProfile(
          birthDate: '2010-05-01',
          heightCm: 170,
          sex: ProfileSex.female,
        ),
      );
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _toEnd(tester);
      expect(find.textContaining('ab 18 Jahren'), findsOne);
      expect(find.byKey(const ValueKey('energy-adopt')), findsNothing);
      await _show(tester, find.text('16 Jahre'));
      expect(find.text('16 Jahre'), findsOne);
    });

    testWidgets('ohne Gewicht im Check-in: Gewicht direkt eintragen', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester, weightKg: null);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      final noWeight = find.textContaining('Noch kein Gewicht im Check-in');
      await _show(tester, noWeight);
      expect(noWeight, findsOne);
      final missing = find.byKey(const ValueKey('energy-result-missing'));
      await _show(tester, missing);
      expect(
        find.descendant(of: missing, matching: find.textContaining('Gewicht')),
        findsOne,
      );

      await _enter(tester, 'energy-weight', '80,47');
      await _expectRow(tester, 'energy-result-rest-day', '2.730 kcal');
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      expect(record.inputOrigins.weightKg, EnergyValueOrigin.manual);
      await finishConfirmation(tester);
    });

    testWidgets('ohne Trainings startet Genau mit leerer Liste', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester, workoutDays: const []);
      await _open(tester, harness);

      final empty = find.textContaining('Keine Einheiten');
      await _show(tester, empty);
      expect(empty, findsOne);
      expect(find.byKey(const ValueKey('energy-session-0')), findsNothing);
      await _show(tester, find.byKey(const ValueKey('energy-daily-sedentary')));
      final daily = tester.widget<GainerListRow>(
        find.byKey(const ValueKey('energy-daily-sedentary')),
      );
      expect(daily.selected, isFalse);
    });

    testWidgets('ohne aktives Körperziel erklärt der Rechner warum', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester, goal: null);
      await _open(tester, harness);

      expect(find.text('Lege zuerst ein Körperziel an.'), findsOne);
    });
  });

  group('Übernahme', () {
    testWidgets('angepasste kcal: Makros folgen, adjustedByUser ist gesetzt', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _enter(tester, 'energy-review-training-kilocalories', '3300');
      await _enter(tester, 'energy-review-rest-kilocalories', '2800');

      // Wie Fall „genau-aufbau-nur-kcal“: Fett 78 g, Kohlenhydrate 488/363 g.
      expect(await _textOf(tester, 'energy-review-training-fatG'), '78');
      expect(await _textOf(tester, 'energy-review-training-carbsG'), '488');
      expect(await _textOf(tester, 'energy-review-rest-carbsG'), '363');
      await _adopt(tester);

      expect(find.text('Kalorienziel ab heute: 3.300 / 2.800 kcal'), findsOne);
      final saved = (await harness.current(tester))!;
      expect(saved.kilocalories, 3300);
      expect(saved.fatGrams, 78);
      expect(saved.carbohydrateGrams, 488);
      expect(saved.restDay?.carbohydrateGrams, 363);
      expect(saved.derivation?['adjustedByUser'], isTrue);
      expect(saved.derivation?['userAdjustment'], isNotNull);
      expect(
        saved.reason,
        endsWith('angepasst: Trainingstag 3.300, Ruhetag 2.800 kcal'),
      );
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      // Die reine Formelbasis bleibt unverändert.
      expect(record.formula.results.targets.trainingDayKcal, 3138);
      expect(record.formula.results.total.formulaTdeeKcal, 2587);
      await finishConfirmation(tester);
    });

    testWidgets('ausdrücklich geänderte Makros bleiben erhalten', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _enter(tester, 'energy-review-rest-fatG', '90');
      await _enter(tester, 'energy-review-rest-carbsG', '300');
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      expect(saved.restDay?.fatGrams, 90);
      expect(saved.restDay?.carbohydrateGrams, 300);
      expect(saved.derivation?['adjustedByUser'], isTrue);
      await finishConfirmation(tester);
    });

    testWidgets('mehr als 10 % Abweichung der Makros: Hinweis, kein Sperren', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      // 161·4 + 150·4 + 76·9 = 1.928 kcal statt 2.730 kcal.
      await _enter(tester, 'energy-review-rest-carbsG', '150');

      final hint = find.text(
        'Aus den Makros: 1.928 kcal. Das sind mehr als 10 % neben den '
        'Kalorien.',
      );
      await _show(tester, hint);
      expect(hint, findsOne);
      await _show(tester, find.byKey(const ValueKey('energy-adopt')));
      final button = tester.widget<GainerPillButton>(
        find.byKey(const ValueKey('energy-adopt')),
      );
      expect(button.onPressed, isNotNull);
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      expect(saved.restDay?.carbohydrateGrams, 150);
      expect(saved.restDay?.kilocalories, 2730);
      await finishConfirmation(tester);
    });

    testWidgets('ein übernommener Vorschlag ohne aktuelle Daten zeigt keine '
        'alte Herleitung', (tester) async {
      _size(tester);
      final harness = await _setUp(tester, workoutDays: const []);
      await tester.runAsync(
        () => harness.nutrition.saveCalculatedTargets(
          training: const NutritionDayTarget(
            inputMode: NutritionTargetInputMode.grams,
            kilocalories: 3138,
            proteinGrams: 161,
            carbohydrateGrams: 452,
            fatGrams: 76,
          ),
          restDay: const NutritionDayTarget(
            inputMode: NutritionTargetInputMode.grams,
            kilocalories: 2730,
            proteinGrams: 161,
            carbohydrateGrams: 350,
            fatGrams: 76,
          ),
          saltGrams: null,
          fiberGrams: null,
          calculation: _savedCase4(),
        ),
      );
      await _open(tester, harness);

      final row = find.byKey(const ValueKey('energy-session-0'));
      await _show(tester, row);
      expect(
        find.descendant(
          of: row,
          matching: find.text(
            '2× pro Woche · 75 min · Moderat\n'
            'Vorschlag der letzten Berechnung',
          ),
        ),
        findsOne,
      );
      expect(find.textContaining('Krafttrainings in 4 Wochen'), findsNothing);
      await _expectRow(tester, 'energy-result-training-day', '3.138 kcal');
    });

    testWidgets('weicht der aktuelle Vorschlag ab, ist die wiederhergestellte '
        'Einheit nur als früherer Vorschlag benannt', (tester) async {
      _size(tester);
      // Drei Trainings pro Woche statt der gespeicherten zwei.
      final harness = await _setUp(
        tester,
        workoutDays: const [2, 4, 6, 9, 11, 13, 16, 18, 20, 23, 25, 27],
      );
      await tester.runAsync(
        () => harness.nutrition.saveCalculatedTargets(
          training: const NutritionDayTarget(
            inputMode: NutritionTargetInputMode.grams,
            kilocalories: 3138,
            proteinGrams: 161,
            carbohydrateGrams: 452,
            fatGrams: 76,
          ),
          restDay: null,
          saltGrams: null,
          fiberGrams: null,
          calculation: _savedCase4(),
        ),
      );
      await _open(tester, harness);

      await _expectRow(
        tester,
        'energy-session-0',
        '2× pro Woche · 75 min · Moderat\nVorschlag der letzten Berechnung',
      );
      expect(find.textContaining('in 4 Wochen'), findsNothing);
    });

    testWidgets('ein Speicherfehler verschwindet mit der nächsten Eingabe', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      harness.nutrition.failSaving = true;
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');
      await _adopt(tester);
      await _show(tester, find.byKey(const ValueKey('energy-review-error')));
      expect(find.text(_FailableNutrition.message), findsOne);

      await _enter(tester, 'energy-weight', '81');

      await _show(tester, find.byKey(const ValueKey('energy-adopt')));
      expect(find.byKey(const ValueKey('energy-review-error')), findsNothing);
    });

    testWidgets('eine geänderte Größe verwirft Anpassungen und '
        'Speicherfehler', (tester) async {
      _size(tester);
      final harness = await _setUp(tester);
      harness.nutrition.failSaving = true;
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');
      await _enter(tester, 'energy-review-training-kilocalories', '3300');
      await _adopt(tester);
      await _show(tester, find.byKey(const ValueKey('energy-review-error')));

      await _changeHeight(tester, harness);

      await _show(tester, find.byKey(const ValueKey('energy-adopt')));
      expect(find.byKey(const ValueKey('energy-review-error')), findsNothing);
      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        isNot(anyOf('3300', '3.300', '3138', '3.138')),
      );
      harness.nutrition.failSaving = false;
      await _adopt(tester);
      final saved = (await harness.current(tester))!;
      expect(saved.kilocalories, isNot(3300));
      expect(saved.derivation?['adjustedByUser'], isFalse);
      await finishConfirmation(tester);
    });

    testWidgets('die Begrenzung gilt auch nach dem Vervollständigen des '
        'Profils', (tester) async {
      _size(tester);
      final harness = await _setUp(tester, profile: null);
      await _saveCurrent(tester, harness, kilocalories: 2788);
      await _open(tester, harness, recalculation: _hint);

      await _saveOnProfilePage(
        tester,
        find.byKey(const ValueKey('energy-profile-complete')),
        harness.personalData,
        _adult,
        {
          UserProfileField.birthDate,
          UserProfileField.heightCm,
          UserProfileField.sex,
        },
      );

      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '2.988',
      );
    });

    testWidgets('ungültige Werte sperren die Übernahme mit Erklärung', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');

      await _enter(tester, 'energy-review-training-proteinG', '0');

      await _show(tester, find.byKey(const ValueKey('energy-review-error')));
      final button = tester.widget<GainerPillButton>(
        find.byKey(const ValueKey('energy-adopt')),
      );
      expect(button.onPressed, isNull);
      expect(await harness.current(tester), isNull);
    });

    testWidgets('Schnell-Modus speichert ein Ziel ohne Ruhetag', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);

      await tester.tap(find.text('Schnell'));
      await tester.pumpAndSettle();
      await _tap(tester, 'energy-pal-moderate');
      await _show(tester, find.byKey(const ValueKey('energy-result-target')));
      expect(
        find.byKey(const ValueKey('energy-result-rest-day')),
        findsNothing,
      );
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      expect(saved.restDay, isNull);
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      expect(record.inputOrigins.sessions, isEmpty);
      expect(record.inputOrigins.palLevel, EnergyValueOrigin.manual);
      await finishConfirmation(tester);
    });
  });

  group('Neuberechnung aus dem Hinweis', () {
    testWidgets('+350 kcal: Vorschlag +200 an beiden Tagen, gespeichert als '
        'Begrenzung', (tester) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _saveCurrent(tester, harness, kilocalories: 2788);
      await _open(tester, harness, recalculation: _hint);

      // Berechnet 3.138 und 2.730 kcal, bisher 2.788: Korrektur −150.
      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '2.988',
      );
      expect(await _textOf(tester, 'energy-review-rest-kilocalories'), '2.580');
      expect(await _textOf(tester, 'energy-review-rest-fatG'), '72');
      await _expectRow(
        tester,
        'energy-limit',
        'Berechnet: Trainingstag 3.138 kcal, Ruhetag 2.730 kcal',
      );
      expect(find.text(EnergyLabels.limitExplanation), findsOne);
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      expect(saved.kilocalories, 2988);
      expect(saved.restDay?.kilocalories, 2580);
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      expect(record.adjustedByUser, isFalse);
      expect(record.limit?.correctionKcal, -150);
      expect(saved.reason, contains('begrenzt auf ±200 kcal'));
      await finishConfirmation(tester);
    });

    testWidgets('+150 kcal: keine Begrenzung', (tester) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _saveCurrent(tester, harness, kilocalories: 2988);
      await _open(tester, harness, recalculation: _hint);

      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '3.138',
      );
      expect(find.byKey(const ValueKey('energy-limit')), findsNothing);
    });

    testWidgets('„Vollen Wert übernehmen“ trägt die berechneten kcal ein', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _saveCurrent(tester, harness, kilocalories: 2788);
      await _open(tester, harness, recalculation: _hint);

      await _tap(tester, 'energy-limit-full');

      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '3.138',
      );
      expect(await _textOf(tester, 'energy-review-rest-kilocalories'), '2.730');
      expect(await _textOf(tester, 'energy-review-rest-fatG'), '76');
      expect(find.byKey(const ValueKey('energy-limit-full')), findsNothing);
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      expect(saved.kilocalories, 3138);
      expect(saved.restDay?.kilocalories, 2730);
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      expect(record.limit, isNotNull);
      expect(record.adjustedByUser, isTrue);
      await finishConfirmation(tester);
    });

    testWidgets('ein Richtungswechsel des Körperziels wird nicht begrenzt', (
      tester,
    ) async {
      _size(tester);
      // Gespeichert ist Aufbau mit 3.138 kcal, das Körperziel ist jetzt Diät.
      final harness = await _setUp(tester, goal: BodyGoalKind.cut);
      await _saveCurrent(tester, harness, kilocalories: 3138);
      await _open(tester, harness, recalculation: _hint);

      final kilocalories = await _textOf(
        tester,
        'energy-review-training-kilocalories',
      );
      expect(double.parse(kilocalories), lessThan(3138 - 200));
      expect(find.byKey(const ValueKey('energy-limit')), findsNothing);
    });

    testWidgets('eine geänderte Eingabe wird erneut begrenzt', (tester) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _saveCurrent(tester, harness, kilocalories: 2788);
      await _open(tester, harness, recalculation: _hint);

      await _tap(tester, 'energy-daily-light');

      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '2.988',
      );
    });

    testWidgets('übernommene Vorschläge folgen den aktuellen, eigene Angaben '
        'bleiben', (tester) async {
      _size(tester);
      // Drei Trainings pro Woche statt der gespeicherten zwei.
      final harness = await _setUp(
        tester,
        workoutDays: const [2, 4, 6, 9, 11, 13, 16, 18, 20, 23, 25, 27],
      );
      await _saveCurrent(tester, harness, kilocalories: 3138);
      await _open(tester, harness, recalculation: _hint);

      // Die Einheit war ein Vorschlag und folgt dem aktuellen.
      await _expectRow(
        tester,
        'energy-session-0',
        '3× pro Woche · 75 min · Moderat\n'
            '12 Krafttrainings in 4 Wochen, Ø 75 min',
      );
      // Die Alltagsstufe war eine eigene Angabe und bleibt.
      final sedentary = find.byKey(const ValueKey('energy-daily-sedentary'));
      await _show(tester, sedentary);
      expect(tester.widget<GainerListRow>(sedentary).selected, isTrue);
    });
  });

  testWidgets('unverändert gesicherte Einheit bleibt ein Vorschlag und '
      'Anpassungen bleiben', (tester) async {
    _size(tester);
    final harness = await _setUp(tester);
    await _open(tester, harness);
    await _tap(tester, 'energy-daily-sedentary');
    await _enter(tester, 'energy-review-training-kilocalories', '3300');

    await _tap(tester, 'energy-session-0');
    await tester.tap(find.byKey(const ValueKey('energy-session-save')));
    await tester.pumpAndSettle();

    final derivation = find.textContaining(
      '8 Krafttrainings in 4 Wochen, Ø 75 min',
    );
    await _show(tester, find.byKey(const ValueKey('energy-session-0')));
    expect(derivation, findsOne);
    expect(
      await _textOf(tester, 'energy-review-training-kilocalories'),
      '3300',
    );
    await _adopt(tester);

    final saved = (await harness.current(tester))!;
    final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
    expect(record.inputOrigins.sessions, [EnergyValueOrigin.suggested]);
    expect(saved.derivation?['adjustedByUser'], isTrue);
    expect(saved.kilocalories, 3300);
    await finishConfirmation(tester);
  });

  group('Wechsel der Gewichtseinheit', () {
    testWidgets('das Gewicht aus dem Check-in folgt der Einheit', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');
      await _enter(tester, 'energy-review-training-kilocalories', '3300');

      await _switchUnit(tester, harness, WeightUnit.lbs);

      // Eine neue Einheit ändert die Rechnung nicht, Anpassungen bleiben.
      expect(
        await _textOf(tester, 'energy-review-training-kilocalories'),
        '3300',
      );
      expect(await _textOf(tester, 'energy-weight'), '177,41');
      final footer = find.textContaining(
        'Gewicht aus dem Check-in vom 29. Nov.',
      );
      await _show(tester, footer);
      expect(footer, findsOne);
      await _expectRow(tester, 'energy-result-rest-day', '2.730 kcal');

      await _switchUnit(tester, harness, WeightUnit.kg);

      expect(await _textOf(tester, 'energy-weight'), '80,47');
    });

    testWidgets('ein eingetragenes Gewicht folgt der Einheit', (tester) async {
      _size(tester);
      final harness = await _setUp(tester, weightKg: null);
      await _open(tester, harness);
      await _tap(tester, 'energy-daily-sedentary');
      await _enter(tester, 'energy-weight', '80,47');

      await _switchUnit(tester, harness, WeightUnit.lbs);

      expect(await _textOf(tester, 'energy-weight'), '177,41');
      await _expectRow(tester, 'energy-result-rest-day', '2.730 kcal');
      await _enter(tester, 'energy-weight', '200');
      await _adopt(tester);

      final saved = (await harness.current(tester))!;
      final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
      expect(
        record.formula.inputs.person.weightKg,
        closeTo(WeightUnit.lbs.toKg(200), 0.01),
      );
      await finishConfirmation(tester);
    });
  });

  testWidgets('Einheiten lassen sich ändern, löschen und hinzufügen', (
    tester,
  ) async {
    _size(tester);
    final harness = await _setUp(tester);
    await _open(tester, harness);
    await _tap(tester, 'energy-daily-sedentary');

    await _tap(tester, 'energy-session-0');
    await tester.enterText(
      find.byKey(const ValueKey('energy-session-minutes')),
      '60',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('energy-session-save')));
    await tester.pumpAndSettle();
    expect(find.text('2× pro Woche · 60 min · Moderat'), findsOne);
    expect(find.textContaining('Krafttrainings in 4 Wochen'), findsNothing);

    await _tap(tester, 'energy-session-0');
    // „Einheit entfernen“ steht unter der Liste der Arten und kann unter dem
    // Rand liegen; das Sheet scrollt.
    final remove = find.byKey(const ValueKey('energy-session-remove'));
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('energy-session-0')), findsNothing);

    await _tap(tester, 'energy-session-add');
    await tester.tap(find.byKey(const ValueKey('energy-session-kind-Running')));
    await tester.enterText(
      find.byKey(const ValueKey('energy-session-per-week')),
      '1,5',
    );
    await tester.enterText(
      find.byKey(const ValueKey('energy-session-minutes')),
      '45',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('energy-session-save')));
    await tester.pumpAndSettle();
    expect(find.text('Laufen'), findsOne);
    expect(find.text('1,5× pro Woche · 45 min · Moderat'), findsOne);
    await _adopt(tester);

    final saved = (await harness.current(tester))!;
    final record = EnergyDerivationRecord.tryParse(saved.derivation)!;
    expect(record.formula.inputs.activity.sessions.single.kind, 'Running');
    expect(record.inputOrigins.sessions, [EnergyValueOrigin.manual]);
    await finishConfirmation(tester);
  });

  for (final scale in const [1.3, 1.5, 2.0]) {
    testWidgets('Textgröße $scale: keine Zeile läuft über', (tester) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _open(tester, harness, textScale: scale);
      await _tap(tester, 'energy-daily-sedentary');

      for (final key in const [
        'energy-weight',
        'energy-body-fat',
        'energy-daily-veryActive',
        'energy-session-0',
        'energy-session-add',
        'energy-goal',
        'energy-rate',
        'energy-result-tdee',
        'energy-result-rest-day',
        'energy-result-training-day',
        'energy-other-formulas',
        'energy-review-training-kilocalories',
        'energy-review-rest-fatG',
        'energy-adopt',
      ]) {
        await _show(tester, find.byKey(ValueKey(key)));
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        expect(tester.takeException(), isNull, reason: key);
      }
    });
  }

  for (final scale in const [1.3, 2.0]) {
    testWidgets('Textgröße $scale: Begrenzung läuft nicht über', (
      tester,
    ) async {
      _size(tester);
      final harness = await _setUp(tester);
      await _saveCurrent(tester, harness, kilocalories: 2788);
      await _open(tester, harness, textScale: scale, recalculation: _hint);

      for (final key in const [
        'energy-limit',
        'energy-limit-full',
        'energy-review-training-kilocalories',
        'energy-review-rest-fatG',
        'energy-adopt',
      ]) {
        await _show(tester, find.byKey(ValueKey(key)));
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        expect(tester.takeException(), isNull, reason: key);
      }
    });

    testWidgets('Textgröße $scale: Begrenzung und Anpassung in der '
        'Herleitung laufen nicht über', (tester) async {
      _size(tester);
      final record = EnergyDerivationRecord.fromJson(
        _fixtureCase('neuberechnung-begrenzt-volle-uebernahme')['expected']!
            as Map<String, Object?>,
      );
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: GainerSheetFrame(
            heightFactor: 0.92,
            child: EnergyDerivationSheet(record: record),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byKey(const ValueKey('energy-derivation-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final finder in [
        find.byKey(const ValueKey('energy-derivation-limit')),
        find.text('Begrenzt → übernommen.'),
        find.byKey(const ValueKey('energy-derivation-adjustment')),
      ]) {
        await tester.scrollUntilVisible(finder, 120, scrollable: list);
        expect(finder, findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Textgröße $scale: Herleitung und Einheit laufen nicht über', (
      tester,
    ) async {
      _size(tester);
      final record = EnergyDerivationRecord.fromJson(
        _fixtureCase('genau-aufbau-nur-kcal')['expected']!
            as Map<String, Object?>,
      );
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: GainerSheetFrame(
            heightFactor: 0.92,
            child: EnergyDerivationSheet(record: record),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byKey(const ValueKey('energy-derivation-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final finder in [
        find.byKey(const ValueKey('energy-derivation-rest-day')),
        find.text('Berechnet → übernommen.'),
        find.byKey(const ValueKey('energy-result-training-day')),
        find.byKey(const ValueKey('energy-other-formulas')),
        find.text('Krafttraining'),
        find.text('Tempo'),
      ]) {
        await tester.scrollUntilVisible(finder, 120, scrollable: list);
        expect(finder, findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: const GainerSheetFrame(
            heightFactor: 0.92,
            child: EnergySessionSheet(
              initial: EnergySession(
                kind: EnergyActivityKinds.strength,
                perWeek: 2,
                minutes: 75,
                intensity: EnergyIntensity.moderate,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final key in const [
        'energy-session-per-week',
        'energy-session-minutes',
        'energy-session-intensity',
        'energy-session-kind-StairStepper',
        'energy-session-remove',
      ]) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey(key)),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull, reason: key);
      }
    });
  }

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('Rechner-Sheet ${brightness.name}', (tester) async {
      _size(tester, height: 2400);
      final harness = await _setUp(tester);
      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          home: GainerSheetFrame(
            heightFactor: 0.98,
            child: EnergyCalculatorSheet(feature: harness.feature),
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('energy-daily-sedentary')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(GainerSheetFrame),
        matchesGoldenFile(
          'goldens/energy_calculator_sheet_${brightness.name}.png',
        ),
      );
    }, tags: ['golden']);
  }

  // Mischung aus Formel und Verlauf als Skala im Ergebnis (Graphit).
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('Ergebnis mit Verlauf ${brightness.name}', (tester) async {
      _size(tester, height: 2600);
      final harness = await _setUp(tester)
        ..observed = () async => _observedWith();
      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          home: GainerSheetFrame(
            heightFactor: 0.98,
            child: EnergyCalculatorSheet(feature: harness.feature),
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('energy-daily-sedentary')));
      await _settle(tester);

      expect(find.byKey(const ValueKey('energy-result-formula')), findsOne);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(GainerSheetFrame),
        matchesGoldenFile(
          'goldens/energy_calculator_observed_${brightness.name}.png',
        ),
      );
    }, tags: ['golden']);
  }

  testWidgets('Rechner-Sheet mit Begrenzung light', (tester) async {
    _size(tester, height: 2600);
    final harness = await _setUp(tester);
    await _saveCurrent(tester, harness, kilocalories: 2788);
    await tester.pumpWidget(
      trainingTestApp(
        home: GainerSheetFrame(
          heightFactor: 0.98,
          child: EnergyCalculatorSheet(
            feature: harness.feature,
            recalculation: _hint,
          ),
        ),
      ),
    );
    await _settle(tester);

    expect(find.byKey(const ValueKey('energy-limit')), findsOne);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(GainerSheetFrame),
      matchesGoldenFile('goldens/energy_calculator_sheet_limit_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Herleitungs-Sheet mit Begrenzung light', (tester) async {
    _size(tester, height: 2400);
    final record = EnergyDerivationRecord.fromJson(
      _fixtureCase('neuberechnung-begrenzt-volle-uebernahme')['expected']!
          as Map<String, Object?>,
    );
    await tester.pumpWidget(
      trainingTestApp(
        home: GainerSheetFrame(
          heightFactor: 0.98,
          child: EnergyDerivationSheet(record: record),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(GainerSheetFrame),
      matchesGoldenFile('goldens/energy_derivation_sheet_limit_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Herleitungs-Sheet light', (tester) async {
    _size(tester, height: 2200);
    final record = EnergyDerivationRecord.fromJson(
      _fixtureCase('genau-aufbau-nur-kcal')['expected']!
          as Map<String, Object?>,
    );
    await tester.pumpWidget(
      trainingTestApp(
        home: GainerSheetFrame(
          heightFactor: 0.98,
          child: EnergyDerivationSheet(record: record),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(GainerSheetFrame),
      matchesGoldenFile('goldens/energy_derivation_sheet_light.png'),
    );
  }, tags: ['golden']);
}

/// Die gespeicherte Zielphase aus Fall 4 der Fixture.
NutritionTargetCalculation _savedCase4() {
  final testCase = _fixtureCase('genau-aufbau-unveraendert');
  return NutritionTargetCalculation(
    algorithmVersion: 'kcal-calc-v1',
    reason: testCase['reasonText']! as String,
    derivation: testCase['expected']! as Map<String, Object?>,
    bodyGoalId: _goalId,
  );
}
