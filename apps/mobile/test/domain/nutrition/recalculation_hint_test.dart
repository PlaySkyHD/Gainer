import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/activity_suggestions.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/observed_expenditure.dart';
import 'package:gainer_mobile/domain/models/nutrition/recalculation_hint.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../support/contract_fixture.dart';

const _accountId = '00000000-0000-4000-8000-000000000418';
const _otherAccountId = '00000000-0000-4000-8000-000000000419';

/// Hinweis zur Neuberechnung; dieselben Fälle prüft der Server
/// (`RecalculationHints.cs`).
void main() {
  final records = {
    for (final item in loadFixtureCases('energy-derivation-record.json'))
      if (item['expected'] != null)
        item['name']! as String: item['expected']! as Map<String, Object?>,
  };

  group('Fixture', () {
    for (final testCase in loadFixtureCases('recalculation-hint.json')) {
      test('${testCase['name']}', () {
        final hint = RecalculationHints.evaluate(_state(testCase, records));
        final expected = testCase['expected'] as Map<String, Object?>?;
        if (expected == null) {
          expect(hint, isNull);
          return;
        }
        expect(hint, isNotNull);
        expect(hint!.reason.name, expected['reason']);
        expect(hint.ageDays, expected['ageDays']);
        expect(hint.weightChangeKg, expected['weightChangeKg']);
        expect(hint.expenditureChangeKcal, expected['expenditureChangeKcal']);
        expect(hint.dailyActivityLevel?.name, expected['dailyActivityLevel']);
        final target = testCase['target']! as Map<String, Object?>;
        expect(hint.targetVersionId, target['targetVersionId']);
        expect(hint.previousKcal, target['kilocalories']);
      });
    }
  });

  group('Grenzen', () {
    test('Gewicht: 2 kg oder 2,5 %, was zuerst erreicht ist', () {
      expect(RecalculationHints.weightChanged(80.47, 78.48), isFalse);
      expect(RecalculationHints.weightChanged(80.47, 78.47), isTrue);
      expect(RecalculationHints.weightChanged(80.47, 82.46), isFalse);
      expect(RecalculationHints.weightChanged(80.47, 82.47), isTrue);
      // 2,5 % von 60 kg sind 1,5 kg.
      expect(RecalculationHints.weightChanged(60, 58.51), isFalse);
      expect(RecalculationHints.weightChanged(60, 58.5), isTrue);
    });

    test('Gesamtumsatz: 75 kcal oder 3 %, was zuerst erreicht ist', () {
      expect(RecalculationHints.expenditureChanged(3000, 3074), isFalse);
      expect(RecalculationHints.expenditureChanged(3000, 3075), isTrue);
      expect(RecalculationHints.expenditureChanged(3000, 2925), isTrue);
      // 3 % von 2.000 kcal sind 60 kcal.
      expect(RecalculationHints.expenditureChanged(2000, 2059), isFalse);
      expect(RecalculationHints.expenditureChanged(2000, 2060), isTrue);
    });

    test('Ø-Gewicht: sieben Tage bis heute, je Tag ein Wert', () {
      final today = LocalDay(2026, 12, 20);
      expect(
        RecalculationHints.averageWeight(const [
          RecalculationWeight(localDate: '2026-12-21', weightKg: 99),
          RecalculationWeight(localDate: '2026-12-20', weightKg: 80),
          RecalculationWeight(localDate: '2026-12-20', weightKg: 90),
          RecalculationWeight(localDate: '2026-12-14', weightKg: 82),
          RecalculationWeight(localDate: '2026-12-13', weightKg: 50),
        ], today),
        81,
      );
      expect(RecalculationHints.averageWeight(const [], today), isNull);
    });

    test('Ruhezeit 14 Tage und Routine nach 28 Tagen', () {
      RecalculationReason? reasonOn(LocalDay today, {double weight = 80.47}) =>
          RecalculationHints.evaluate(
            _baseState(
              records,
              today: today,
              weights: [
                RecalculationWeight(localDate: today.toIso(), weightKg: weight),
              ],
            ),
          )?.reason;

      expect(reasonOn(LocalDay(2026, 12, 13), weight: 76), isNull);
      expect(
        reasonOn(LocalDay(2026, 12, 14), weight: 76),
        RecalculationReason.weight,
      );
      expect(reasonOn(LocalDay(2026, 12, 27)), isNull);
      expect(reasonOn(LocalDay(2026, 12, 28)), RecalculationReason.age);
    });
  });

  group('Rate verfehlt', () {
    ObservedExpenditureWindow window(String through, double trend) =>
        ObservedExpenditureWindow(
          algorithmVersion: 'tdee-observed-v1',
          windowFrom: '2026-11-01',
          windowThrough: through,
          completeDays: 26,
          weighIns: 24,
          trendKgPerWeek: trend,
          observedTdeeKcal: 2566,
          formulaTdeeKcal: 2587,
          observedWeight: 0.69,
        );
    final missed = ObservedExpenditure(
      current: window('2026-12-29', 0.12),
      previousWeek: window('2026-12-22', 0.10),
    );
    RecalculationHint? on(LocalDay today, {ObservedExpenditure? observed}) =>
        RecalculationHints.evaluate(
          _baseState(
            records,
            today: today,
            weights: [
              RecalculationWeight(localDate: today.toIso(), weightKg: 80.47),
            ],
            observed: observed,
          ),
        );

    test('vor der Routine-Prüfung, nach der Ruhezeit', () {
      expect(on(LocalDay(2026, 12, 13), observed: missed), isNull);
      final hint = on(LocalDay(2026, 12, 14), observed: missed)!;
      expect(hint.reason, RecalculationReason.rateMiss);
      expect(hint.rateMiss!.deltaKcal, 160);
      expect(
        on(LocalDay(2026, 12, 30), observed: missed)!.reason,
        RecalculationReason.rateMiss,
      );
    });

    test('offline bleibt es bei der Routine-Prüfung', () {
      expect(on(LocalDay(2026, 12, 30))!.reason, RecalculationReason.age);
    });

    test('ein geändertes Gewicht geht vor', () {
      final hint = RecalculationHints.evaluate(
        _baseState(
          records,
          today: LocalDay(2026, 12, 30),
          weights: const [
            RecalculationWeight(localDate: '2026-12-30', weightKg: 76),
          ],
          observed: missed,
        ),
      );
      expect(hint!.reason, RecalculationReason.weight);
    });
  });

  group('Körperziel', () {
    test('Änderung unter gleicher ID zählt, Anzeigedaten nicht', () {
      const goal = BodyGoal(
        kind: BodyGoalKind.bulk,
        startWeightKg: 80.5,
        targetWeightKg: 85,
        startDate: '2026-11-01',
        targetDate: '2027-03-31',
        createdAtUtc: '2026-11-01T08:00:00Z',
        endedAtUtc: null,
      );
      const recreated = BodyGoal(
        kind: BodyGoalKind.bulk,
        startWeightKg: 80.5,
        targetWeightKg: 85,
        startDate: '2026-11-01',
        targetDate: '2027-03-31',
        createdAtUtc: '2026-12-01T09:30:00Z',
        endedAtUtc: null,
      );
      const changed = BodyGoal(
        kind: BodyGoalKind.bulk,
        startWeightKg: 80.5,
        targetWeightKg: 84.99,
        startDate: '2026-11-01',
        targetDate: '2027-03-31',
        createdAtUtc: '2026-11-01T08:00:00Z',
        endedAtUtc: null,
      );
      RecalculationReason? reasonWith(BodyGoal value) =>
          RecalculationHints.evaluate(
            _baseState(
              records,
              today: LocalDay(2026, 12, 2),
              activeGoal: RecalculationHints.goalSnapshot(_goalId, value),
            ),
          )?.reason;

      expect(reasonWith(goal), isNull);
      expect(reasonWith(recreated), isNull);
      expect(reasonWith(changed), RecalculationReason.bodyGoal);
    });
  });

  group('Ausblenden', () {
    final today = LocalDay(2026, 12, 28);
    RecalculationState routine({
      LocalDay? on,
      EnergyBodyGoalSnapshot? activeGoal,
      String targetVersionId = 't-1',
    }) => _baseState(
      records,
      today: on ?? today,
      activeGoal: activeGoal,
      targetVersionId: targetVersionId,
    );

    test('schiebt den Hinweis 14 Tage auf', () {
      final hint = RecalculationHints.evaluate(routine())!;
      final snooze = RecalculationHints.snooze(
        hint,
        accountId: _accountId,
        today: today,
      );

      expect(snooze.until, '2027-01-11');
      expect(
        RecalculationHints.visible(
          routine(on: LocalDay(2027, 1, 10)),
          accountId: _accountId,
          snooze: snooze,
        ),
        isNull,
      );
      expect(
        RecalculationHints.visible(
          routine(on: LocalDay(2027, 1, 11)),
          accountId: _accountId,
          snooze: snooze,
        ),
        isNotNull,
      );
    });

    test('gilt nur für das Konto, das ausgeblendet hat', () {
      final snooze = RecalculationHints.snooze(
        RecalculationHints.evaluate(routine())!,
        accountId: _accountId,
        today: today,
      );

      expect(
        RecalculationHints.visible(
          routine(),
          accountId: _otherAccountId,
          snooze: snooze,
        ),
        isNotNull,
      );
    });

    test('gilt nur für die ausgeblendete Zielphase', () {
      final snooze = RecalculationHints.snooze(
        RecalculationHints.evaluate(routine())!,
        accountId: _accountId,
        today: today,
      );

      expect(
        RecalculationHints.visible(
          routine(targetVersionId: 't-2'),
          accountId: _accountId,
          snooze: snooze,
        ),
        isNotNull,
      );
    });

    test('ein geändertes Körperziel hebt das Ausblenden auf', () {
      final snooze = RecalculationHints.snooze(
        RecalculationHints.evaluate(routine())!,
        accountId: _accountId,
        today: today,
      );
      final newGoal = _goal(
        id: '5d1e2f30-0000-4000-8000-000000000001',
        targetWeightKg: 87,
      );

      final hint = RecalculationHints.visible(
        routine(activeGoal: newGoal),
        accountId: _accountId,
        snooze: snooze,
      );

      expect(hint?.reason, RecalculationReason.bodyGoal);
    });

    test(
      'ein gleich neu angelegtes Körperziel hebt das Ausblenden nicht auf',
      () {
        final snooze = RecalculationHints.snooze(
          RecalculationHints.evaluate(routine())!,
          accountId: _accountId,
          today: today,
        );
        final sameGoal = _goal(
          id: '5d1e2f30-0000-4000-8000-000000000001',
          startDate: '2026-12-01',
        );

        expect(
          RecalculationHints.visible(
            routine(activeGoal: sameGoal),
            accountId: _accountId,
            snooze: snooze,
          ),
          isNull,
        );
      },
    );

    test('ein ausgeblendeter Körperziel-Hinweis bleibt ausgeblendet', () {
      final newGoal = _goal(
        id: '5d1e2f30-0000-4000-8000-000000000001',
        targetWeightKg: 87,
      );
      final state = routine(activeGoal: newGoal);
      final snooze = RecalculationHints.snooze(
        RecalculationHints.evaluate(state)!,
        accountId: _accountId,
        today: today,
      );

      expect(
        RecalculationHints.visible(
          state,
          accountId: _accountId,
          snooze: snooze,
        ),
        isNull,
      );
    });

    test('liest nur vollständige Werte zurück', () {
      final snooze = RecalculationSnooze.fromJson({
        'accountId': _accountId,
        'targetVersionId': 't-1',
        'until': '2027-01-11',
        'goalKey': 'key',
      });
      expect(snooze?.toJson()['until'], '2027-01-11');
      expect(RecalculationSnooze.fromJson({'accountId': _accountId}), isNull);
      expect(RecalculationSnooze.fromJson('kaputt'), isNull);
    });
  });

  group('Neuberechnung', () {
    test('ein manuelles Ziel bekommt nie einen Hinweis', () {
      final state = _baseState(records, today: LocalDay(2027, 3, 1));
      final manual = _target(records['genau-aufbau-unveraendert']!)
          .copyWith(asManual: true);

      expect(
        RecalculationHints.evaluate(
          RecalculationState(
            today: state.today,
            target: manual,
            activeGoal: _goal(id: '5d1e2f30-0000-4000-8000-000000000001'),
            weights: const [
              RecalculationWeight(localDate: '2027-03-01', weightKg: 70),
            ],
          ),
        ),
        isNull,
      );
    });

    test('nur übernommene Vorschläge folgen den aktuellen', () {
      final saved = EnergyDerivationRecord.fromJson(
        records['genau-aufbau-unveraendert']!,
      );
      final suggestion = _suggestion(
        level: EnergyDailyActivityLevel.light,
        sessions: const [
          EnergySession(
            kind: EnergyActivityKinds.strength,
            perWeek: 4,
            minutes: 60,
            intensity: EnergyIntensity.high,
          ),
          EnergySession(
            kind: EnergyActivityKinds.running,
            perWeek: 1,
            minutes: 30,
            intensity: EnergyIntensity.moderate,
          ),
        ],
      );

      final activity = RecalculationHints.activity(saved, suggestion);

      // Die Alltagsstufe war manuell und bleibt.
      expect(activity.dailyActivityLevel, EnergyDailyActivityLevel.sedentary);
      expect(activity.dailyActivityOrigin, EnergyValueOrigin.manual);
      // Die Einheit war ein Vorschlag und folgt dem aktuellen ihrer Art; eine
      // Art, die nicht übernommen war, kommt nicht hinzu.
      expect(
        [
          for (final item in activity.sessions)
            (item.session.kind, item.session.perWeek, item.origin),
        ],
        [(EnergyActivityKinds.strength, 4.0, EnergyValueOrigin.suggested)],
      );
    });

    test('eine gelöschte vorgeschlagene Einheit bleibt gelöscht', () {
      // Fall 4 ohne die vorgeschlagene Krafteinheit übernommen.
      final saved = EnergyDerivationRecord.create(
        derivation: EnergyCalculator.calculate(
          RecalculationHints.input(
            EnergyDerivationRecord.fromJson(
              records['genau-aufbau-unveraendert']!,
            ),
            person: _person,
            weightKg: 80.47,
            activity: const RecalculationActivity(
              mode: EnergyMode.detailed,
              dailyActivityLevel: EnergyDailyActivityLevel.sedentary,
              dailyActivityOrigin: EnergyValueOrigin.manual,
              rate: EnergyRate.moderate,
            ),
            today: LocalDay(2026, 11, 30),
          ),
        ),
        bodyGoal: _goal(),
        origins: const EnergyInputOrigins(
          weightKg: EnergyValueOrigin.checkIn,
          dailyActivityLevel: EnergyValueOrigin.manual,
        ),
      );
      final suggestion = _suggestion(
        level: EnergyDailyActivityLevel.sedentary,
        sessions: const [
          EnergySession(
            kind: EnergyActivityKinds.strength,
            perWeek: 2,
            minutes: 75,
            intensity: EnergyIntensity.moderate,
          ),
        ],
      );

      expect(RecalculationHints.activity(saved, suggestion).sessions, isEmpty);
      expect(
        RecalculationHints.evaluate(
          RecalculationState(
            today: LocalDay(2026, 12, 20),
            target: _target(saved.toJson()),
            activeGoal: _goal(),
            weights: const [
              RecalculationWeight(localDate: '2026-12-19', weightKg: 80.47),
            ],
            suggestion: suggestion,
            person: _person,
          ),
        ),
        isNull,
      );
    });

    test('eine eigene Einheit verdrängt den Vorschlag ihrer Art', () {
      final saved = EnergyDerivationRecord.fromJson(
        records['genau-aufbau-nur-kcal']!,
      );
      final suggestion = _suggestion(
        level: EnergyDailyActivityLevel.light,
        sessions: const [
          EnergySession(
            kind: EnergyActivityKinds.strength,
            perWeek: 4,
            minutes: 60,
            intensity: EnergyIntensity.high,
          ),
        ],
      );

      final activity = RecalculationHints.activity(saved, suggestion);

      expect(activity.dailyActivityLevel, EnergyDailyActivityLevel.light);
      expect(activity.sessions.single.session.perWeek, 2);
      expect(activity.sessions.single.origin, EnergyValueOrigin.manual);
    });

    test('nach einer Übernahme aus dem Hinweis gibt es keinen neuen', () {
      final today = LocalDay(2026, 12, 20);
      const weights = [
        RecalculationWeight(localDate: '2026-12-19', weightKg: 78),
      ];
      final suggestion = _suggestion(
        level: EnergyDailyActivityLevel.light,
        sessions: const [
          EnergySession(
            kind: EnergyActivityKinds.strength,
            perWeek: 4,
            minutes: 75,
            intensity: EnergyIntensity.moderate,
          ),
        ],
      );
      final before = _baseState(
        records,
        today: today,
        weights: weights,
        suggestion: suggestion,
      );
      final hint = RecalculationHints.evaluate(before)!;
      final saved = EnergyDerivationRecord.fromJson(
        records['genau-aufbau-unveraendert']!,
      );
      final activity = RecalculationHints.activity(saved, suggestion);

      final adopted = EnergyDerivationRecord.create(
        derivation: EnergyCalculator.calculate(
          RecalculationHints.input(
            saved,
            person: _person,
            weightKg: 78,
            activity: activity,
            today: today,
          ),
        ),
        bodyGoal: saved.bodyGoal,
        origins: EnergyInputOrigins(
          weightKg: EnergyValueOrigin.checkIn,
          dailyActivityLevel: activity.dailyActivityOrigin,
          sessions: [for (final item in activity.sessions) item.origin],
        ),
        limit: EnergyRecalculationLimit(previousKcal: hint.previousKcal),
      );
      final next = _target(adopted.toJson())
          .copyWith(targetVersionId: 't-9', effectiveFrom: today.toIso());

      for (final days in [15, 27]) {
        final day = today.addDays(days);
        expect(
          RecalculationHints.evaluate(
            RecalculationState(
              today: day,
              target: next,
              activeGoal: saved.bodyGoal,
              weights: [
                RecalculationWeight(localDate: day.toIso(), weightKg: 78),
              ],
              suggestion: suggestion,
              person: _person,
            ),
          ),
          isNull,
          reason: 'Tag $days',
        );
      }
    });
  });

  group('Begrenzung', () {
    final derivation = EnergyDerivationRecord.fromJson(
      records['genau-aufbau-unveraendert']!,
    ).formula;
    EnergyDerivationRecord limited(double previousKcal) =>
        EnergyDerivationRecord.create(
          derivation: derivation,
          bodyGoal: _goal(),
          origins: const EnergyInputOrigins(
            weightKg: EnergyValueOrigin.checkIn,
            dailyActivityLevel: EnergyValueOrigin.manual,
            sessions: [EnergyValueOrigin.suggested],
          ),
          limit: EnergyRecalculationLimit(previousKcal: previousKcal),
        );

    test('greift bei +350 kcal mit dem Vorschlag +200 an beiden Tagen', () {
      // Neu 3.138 und 2.730 kcal, bisher 2.788: 2.988 und 2.580.
      final record = limited(2788);

      expect(record.targets.trainingDay.kilocalories, 2988);
      expect(record.targets.restDay!.kilocalories, 2580);
      expect(record.limit!.correctionKcal, -150);
      expect(record.adjustedByUser, isFalse);
      expect(record.toJson()['recalculationLimit'], isNotNull);
      expect(record.reason, contains('begrenzt auf ±200 kcal'));
    });

    test('greift nicht bei +150 kcal', () {
      final record = limited(2988);

      expect(record.targets.trainingDay.kilocalories, 3138);
      expect(record.limit, isNull);
      expect(record.toJson().containsKey('recalculationLimit'), isFalse);
    });

    test('greift bei −350 kcal mit dem Vorschlag −200', () {
      final record = limited(3488);

      expect(record.targets.trainingDay.kilocalories, 3288);
      expect(record.targets.restDay!.kilocalories, 2880);
      // Fett und Kohlenhydrate folgen den kcal.
      expect(record.targets.restDay!.fatG, 80);
      expect(record.targets.trainingDay.carbsG, 481);
    });
  });
}

const _goalId = '3f6c2a10-8a51-4d0a-9d2e-6a1f0c7b5e21';

/// Fall 4 aus #414: Mann, geboren am 10.03.2004, 180,9 cm.
final _person = RecalculationPerson(
  sex: EnergySex.male,
  birthDate: DateTime(2004, 3, 10),
  heightCm: 180.9,
);

EnergyBodyGoalSnapshot _goal({
  String id = _goalId,
  double targetWeightKg = 85,
  String startDate = '2026-11-01',
}) => EnergyBodyGoalSnapshot(
  id: id,
  kind: BodyGoalKind.bulk,
  startWeightKg: 80.5,
  targetWeightKg: targetWeightKg,
  startDate: startDate,
  targetDate: '2027-03-31',
);

ActivitySuggestion _suggestion({
  required EnergyDailyActivityLevel level,
  required List<EnergySession> sessions,
}) => ActivitySuggestion(
  dailyActivityLevel: level,
  avgSteps: 6000,
  stepDays: 20,
  sessions: sessions,
  notes: const [],
);

/// Fall 4 als berechnete Zielphase ab dem 30.11.
RecalculationState _baseState(
  Map<String, Map<String, Object?>> records, {
  required LocalDay today,
  EnergyBodyGoalSnapshot? activeGoal,
  List<RecalculationWeight> weights = const [],
  ActivitySuggestion? suggestion,
  String targetVersionId = 't-1',
  ObservedExpenditure? observed,
}) => RecalculationState(
  today: today,
  target: _target(records['genau-aufbau-unveraendert']!)
      .copyWith(targetVersionId: targetVersionId),
  activeGoal: activeGoal ?? _goal(),
  weights: weights,
  suggestion: suggestion,
  person: _person,
  observed: observed,
);

NutritionTargetVersion _target(Map<String, Object?> derivation) =>
    NutritionTargetVersion(
      targetVersionId: 't-1',
      name: 'Berechnet',
      category: NutritionTargetCategory.values.first,
      effectiveFrom: '2026-11-30',
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 3138,
      proteinGrams: 161,
      carbohydrateGrams: 452,
      fatGrams: 76,
      proteinPercent: null,
      carbohydratePercent: null,
      fatPercent: null,
      origin: NutritionTargetVersion.calculatedOrigin,
      algorithmVersion: 'kcal-calc-v1',
      bodyGoalId: _goalId,
      derivation: derivation,
    );

/// Zustand eines Fixture-Falls.
RecalculationState _state(
  Map<String, Object?> testCase,
  Map<String, Map<String, Object?>> records,
) {
  final target = testCase['target']! as Map<String, Object?>;
  final goal = testCase['activeGoal'] as Map<String, Object?>?;
  final suggestion = testCase['suggestion'] as Map<String, Object?>?;
  final person = testCase['person']! as Map<String, Object?>;
  final derivationCase = target['derivationCase'] as String?;
  return RecalculationState(
    today: LocalDay.parse(testCase['today']! as String),
    target: NutritionTargetVersion(
      targetVersionId: target['targetVersionId']! as String,
      name: 'Ziel',
      category: NutritionTargetCategory.values.first,
      effectiveFrom: target['effectiveFrom']! as String,
      effectiveUntil: null,
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: (target['kilocalories']! as num).toDouble(),
      proteinGrams: 160,
      carbohydrateGrams: 400,
      fatGrams: 80,
      proteinPercent: null,
      carbohydratePercent: null,
      fatPercent: null,
      origin: target['origin']! as String,
      derivation: derivationCase == null
          ? target['derivation'] as Map<String, Object?>?
          : records[derivationCase]!,
    ),
    activeGoal: goal == null
        ? null
        : EnergyBodyGoalSnapshot(
            id: goal['id']! as String,
            kind: BodyGoalKind.values.byName(goal['kind']! as String),
            startWeightKg: (goal['startWeightKg']! as num).toDouble(),
            targetWeightKg: (goal['targetWeightKg']! as num).toDouble(),
            startDate: goal['startDate']! as String,
            targetDate: goal['targetDate'] as String?,
          ),
    weights: [
      for (final item in fixtureList(testCase['weights']))
        _weight(item! as Map<String, Object?>),
    ],
    suggestion: suggestion == null
        ? null
        : ActivitySuggestion(
            dailyActivityLevel: switch (suggestion['dailyActivityLevel']) {
              final String name => EnergyDailyActivityLevel.values.byName(name),
              _ => null,
            },
            avgSteps: null,
            stepDays: 0,
            sessions: [
              for (final item in fixtureList(suggestion['sessions']))
                _session(item! as Map<String, Object?>),
            ],
            notes: const [],
          ),
    person: RecalculationPerson(
      sex: switch (person['sex']) {
        final String name => EnergySex.values.byName(name),
        _ => null,
      },
      birthDate: switch (person['birthDate']) {
        final String date => DateTime.parse(date),
        _ => null,
      },
      heightCm: (person['heightCm'] as num?)?.toDouble(),
    ),
  );
}

RecalculationWeight _weight(Map<String, Object?> json) => RecalculationWeight(
  localDate: json['localDate']! as String,
  weightKg: (json['weightKg']! as num).toDouble(),
);

EnergySession _session(Map<String, Object?> json) => EnergySession(
  kind: json['kind']! as String,
  perWeek: (json['perWeek']! as num).toDouble(),
  minutes: json['minutes']! as int,
  intensity: EnergyIntensity.values.byName(json['intensity']! as String),
);
