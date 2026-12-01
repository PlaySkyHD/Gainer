import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_derivation_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_session_sheet.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';

import '../../support/contract_fixture.dart';
import '../../support/personal_data_support.dart';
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
  final NutritionRepository nutrition;
  final BodyRepository body;
  final PersonalData personalData;
  bool? adopted;

  EnergyCalculatorFeature get feature => EnergyCalculatorFeature(
    nutrition: nutrition,
    body: body,
    personalData: personalData,
  );

  Future<NutritionTargetVersion?> current(WidgetTester tester) =>
      tester.runAsync<NutritionTargetVersion?>(nutrition.currentTargets);
}

/// Speicher mit Körperziel „Aufbau“, Check-in, Profil und acht Trainings à
/// 75 min in den letzten vier Wochen (Vorschlag: 2× pro Woche).
Future<_Harness> _setUp(
  WidgetTester tester, {
  UserProfile? profile = _adult,
  double? weightKg = 80.47,
  BodyGoalKind? goal = BodyGoalKind.bulk,
  bool workouts = true,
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
      NutritionRepository(store: store, ids: id, clock: () => _now),
      body,
      personalDataFor(store, now: _now),
    );
    await _seed(
      created,
      id,
      profile: profile,
      weightKg: weightKg,
      goal: goal,
      workouts: workouts,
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
  required bool workouts,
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
    if (workouts) {
      for (final day in [3, 6, 10, 13, 17, 20, 24, 27]) {
        await _saveWorkout(harness.store, id, day);
      }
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

/// Öffnet den Rechner wie aus dem Körperziel heraus.
Future<void> _open(
  WidgetTester tester,
  _Harness harness, {
  double textScale = 1,
  EnergyTargetAdjustment? initialAdjustment,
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
                initialAdjustment: initialAdjustment,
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

Map<String, Object?> _fixtureCase(String name) =>
    loadFixtureCases('energy-derivation-record.json')
        .singleWhere((item) => item['name'] == name);

void main() {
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
        '3138',
      );
      expect(await _textOf(tester, 'energy-review-rest-kilocalories'), '2730');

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
        '3138',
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

      await _tap(tester, 'energy-profile-complete');
      await _settle(tester);
      expect(find.byType(PersonalDataScreen), findsOne);

      // Wie auf der Seite: speichern, dann zurück zum Rechner. Die Seite hat
      // Abläufe in der Testzone begonnen, also speichert auch der Test dort
      // und lässt Testzone und Datenbank abwechselnd laufen.
      final saving = harness.personalData.save(_adult, {
        UserProfileField.birthDate,
        UserProfileField.heightCm,
        UserProfileField.sex,
      });
      for (var i = 0; i < 80; i++) {
        if (harness.personalData.state.value.values.missingRequired.isEmpty) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
      await saving;
      Navigator.of(tester.element(find.byType(PersonalDataScreen))).pop();
      await _settle(tester);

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
      final harness = await _setUp(tester, workouts: false);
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
      final harness = await _setUp(tester, workouts: false);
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

    testWidgets(
      'ein vorbelegter Übernahmewert erscheint und wird gespeichert',
      (tester) async {
        _size(tester);
        final harness = await _setUp(tester);
        await tester.runAsync(
          () => harness.nutrition.saveCalculatedTargets(
            training: const NutritionDayTarget(
              inputMode: NutritionTargetInputMode.grams,
              kilocalories: 3000,
              proteinGrams: 160,
              carbohydrateGrams: 400,
              fatGrams: 80,
            ),
            restDay: null,
            saltGrams: null,
            fiberGrams: null,
            calculation: _savedCase4(),
          ),
        );
        await _open(
          tester,
          harness,
          initialAdjustment: const EnergyTargetAdjustment(
            trainingDay: EnergyDayAdjustment(kilocalories: 3200),
            restDay: EnergyDayAdjustment(kilocalories: 2792),
          ),
        );

        await _show(tester, find.byKey(const ValueKey('energy-adopt')));
        expect(
          await _textOf(tester, 'energy-review-training-kilocalories'),
          '3200',
        );
        expect(
          await _textOf(tester, 'energy-review-rest-kilocalories'),
          '2792',
        );
        await _adopt(tester);

        final saved = (await harness.current(tester))!;
        expect(saved.kilocalories, 3200);
        expect(saved.restDay?.kilocalories, 2792);
        expect(saved.derivation?['adjustedByUser'], isTrue);
        await finishConfirmation(tester);
      },
    );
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
    await tester.tap(find.byKey(const ValueKey('energy-session-remove')));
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
