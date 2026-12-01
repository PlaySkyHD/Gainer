import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/observed_expenditure.dart';
import 'package:gainer_mobile/domain/models/nutrition/rate_miss_hint.dart';

/// Auslöser „Rate verfehlt Zielband“.
///
/// Aufbau, Fall 4 des Rechners: Anpassung +259 kcal, erwartet
/// 259 · 7 / 5500 = 0,3296 kg/Woche, Band max(0,1648; 0,0025 · 80,47 =
/// 0,2012) = 0,2012. Trend 0,12: |0,12 − 0,3296| = 0,2096 > 0,2012, also
/// verfehlt; Vorschlag round10(0,2096 · 5500 / 7) = round10(164,7) = +160.
///
/// Halten mit 80 kg: Band 0,0025 · 80 = 0,20; Trend +0,21 verfehlt,
/// round10(−0,21 · 7700 / 7) = −230, gedeckelt −200.
void main() {
  group('Aufbau', () {
    final record = _record(goal: EnergyGoal.gain);

    test('Rechenbeispiel aus dem Issue', () {
      final hint = RateMissHints.evaluate(
        record: record,
        observed: _observed(0.12, 0.10),
      );

      expect(hint, isNotNull);
      expect(hint!.expectedKgPerWeek, closeTo(0.3296, 0.0001));
      expect(hint.deltaKcal, 160);
      expect(
        RateMissHints.text(hint),
        'Gewicht steigt langsamer als geplant (+0,12 statt +0,33 kg/Woche). '
        'Ziel um +160 kcal anheben?',
      );
    });

    test('nur ein verfehltes Fenster ergibt keinen Hinweis', () {
      expect(
        RateMissHints.evaluate(record: record, observed: _observed(0.12, 0.30)),
        isNull,
      );
      expect(
        RateMissHints.evaluate(record: record, observed: _observed(0.30, 0.10)),
        isNull,
      );
    });

    test('ohne beobachteten Wert der Vorwoche kein Hinweis', () {
      expect(
        RateMissHints.evaluate(
          record: record,
          observed: _observed(0.12, 0.10, previousObserved: false),
        ),
        isNull,
      );
      expect(
        RateMissHints.evaluate(record: record, observed: _observed(0.12, null)),
        isNull,
      );
    });

    test('zu schnell senkt das Ziel', () {
      final hint = RateMissHints.evaluate(
        record: record,
        observed: _observed(0.62, 0.58),
      );

      expect(hint!.deltaKcal, -200);
      expect(
        RateMissHints.text(hint),
        'Gewicht steigt schneller als geplant (+0,62 statt +0,33 kg/Woche). '
        'Ziel um −200 kcal senken?',
      );
    });
  });

  group('Halten', () {
    final record = _record(goal: EnergyGoal.maintain, weightKg: 80);

    test('steigender Trend senkt um höchstens 200 kcal', () {
      final hint = RateMissHints.evaluate(
        record: record,
        observed: _observed(0.21, 0.22),
      );

      expect(hint!.expectedKgPerWeek, 0);
      expect(RateMissHints.deltaFor(EnergyGoal.maintain, 0, 0.21), -200);
      expect(hint.deltaKcal, -200);
      expect(
        RateMissHints.text(hint),
        'Gewicht steigt statt zu halten (+0,21 kg/Woche). '
        'Ziel um −200 kcal senken?',
      );
    });

    test('fallender Trend hebt an', () {
      final hint = RateMissHints.evaluate(
        record: record,
        observed: _observed(-0.24, -0.30),
      );

      // round10(0,24 · 1100) = round10(264) = 260, gedeckelt 200.
      expect(hint!.deltaKcal, 200);
      expect(RateMissHints.reason(hint), startsWith('Gewicht sinkt'));
    });

    test('flacher Trend und genau die Schwelle ergeben keinen Hinweis', () {
      expect(
        RateMissHints.evaluate(record: record, observed: _observed(0, 0)),
        isNull,
      );
      expect(
        RateMissHints.evaluate(record: record, observed: _observed(0.20, 0.21)),
        isNull,
      );
      expect(RateMissHints.misses(0.20, 0, 80), isFalse);
      expect(RateMissHints.misses(0.21, 0, 80), isTrue);
      expect(RateMissHints.misses(-0.20, 0, 80), isFalse);
    });
  });

  test('Abnahme nutzt 7.700 kcal je kg, auch bei steigendem Trend', () {
    final record = _record(goal: EnergyGoal.lose, weightKg: 80);
    final expected = record.rateTargetKgPerWeek;

    final hint = RateMissHints.evaluate(
      record: record,
      observed: _observed(0.05, 0.02),
    );

    expect(expected, lessThan(0));
    expect(hint!.deltaKcal, -200);
    expect(RateMissHints.reason(hint), startsWith('Gewicht steigt statt'));
  });

  test('ein Trend gegen das Ziel nennt die tatsächliche Richtung', () {
    final gain = RateMissHints.evaluate(
      record: _record(goal: EnergyGoal.gain),
      observed: _observed(-0.10, -0.12),
    )!;
    final flat = RateMissHints.evaluate(
      record: _record(goal: EnergyGoal.gain),
      observed: _observed(0, 0.01),
    )!;
    final lose = RateMissHints.evaluate(
      record: _record(goal: EnergyGoal.lose, weightKg: 80),
      observed: _observed(0.05, 0.02),
    )!;

    expect(
      RateMissHints.reason(gain),
      'Gewicht sinkt statt zu steigen (−0,10 statt +0,33 kg/Woche).',
    );
    expect(RateMissHints.reason(flat), startsWith('Gewicht bleibt gleich'));
    expect(
      RateMissHints.reason(lose),
      startsWith('Gewicht steigt statt zu sinken'),
    );
  });

  test('round10 rundet halbe Schritte weg von null', () {
    expect(ObservedExpenditures.round10(165), 170);
    expect(ObservedExpenditures.round10(-165), -170);
    expect(ObservedExpenditures.round10(164.9), 160);
  });

  test('der Schritt hält Datum, Delta, Trend und erwartete Rate fest', () {
    final hint = RateMissHints.evaluate(
      record: _record(goal: EnergyGoal.gain),
      observed: _observed(0.12, 0.10),
    )!;

    final step = hint.adjustmentOn('2026-12-14');

    expect(step.toJson(), {
      'date': '2026-12-14',
      'deltaKcal': 160,
      'trendKgPerWeek': 0.12,
      'expectedKgPerWeek': hint.expectedKgPerWeek,
    });
  });
}

/// Fall 4 des Rechners (80,47 kg, Genau-Modus, 2 × 75 min Kraft) mit dem
/// gewünschten Ziel.
EnergyDerivationRecord _record({
  required EnergyGoal goal,
  double weightKg = 80.47,
}) {
  final derivation = EnergyCalculator.calculate(
    EnergyCalculatorInput(
      person: EnergyPersonInput(
        sex: EnergySex.male,
        birthDate: DateTime(2004, 3, 10),
        onDate: DateTime(2026, 11, 30),
        heightCm: 180.9,
        weightKg: weightKg,
      ),
      activity: const EnergyActivityInput(
        mode: EnergyMode.detailed,
        dailyActivityLevel: EnergyDailyActivityLevel.sedentary,
        sessions: [
          EnergySession(
            kind: EnergyActivityKinds.strength,
            perWeek: 2,
            minutes: 75,
            intensity: EnergyIntensity.moderate,
          ),
        ],
      ),
      target: EnergyTargetInput(goal: goal, rate: EnergyRate.moderate),
    ),
  );
  return EnergyDerivationRecord.create(
    derivation: derivation,
    bodyGoal: EnergyBodyGoalSnapshot(
      id: '3f6c2a10-8a51-4d0a-9d2e-6a1f0c7b5e21',
      kind: switch (goal) {
        EnergyGoal.gain => BodyGoalKind.bulk,
        EnergyGoal.lose => BodyGoalKind.cut,
        EnergyGoal.maintain => BodyGoalKind.maintain,
      },
      startWeightKg: 80.5,
      targetWeightKg: 85,
      startDate: '2026-11-01',
      targetDate: null,
    ),
    origins: const EnergyInputOrigins(
      weightKg: EnergyValueOrigin.checkIn,
      dailyActivityLevel: EnergyValueOrigin.manual,
      sessions: [EnergyValueOrigin.suggested],
    ),
  );
}

ObservedExpenditure _observed(
  double? trend,
  double? previousTrend, {
  bool previousObserved = true,
}) => ObservedExpenditure(
  current: _window('2026-11-02', '2026-11-29', trend, observed: true),
  previousWeek: _window(
    '2026-10-26',
    '2026-11-22',
    previousTrend,
    observed: previousObserved,
  ),
);

ObservedExpenditureWindow _window(
  String from,
  String through,
  double? trend, {
  required bool observed,
}) => ObservedExpenditureWindow(
  algorithmVersion: 'tdee-observed-v1',
  windowFrom: from,
  windowThrough: through,
  completeDays: observed ? 26 : 11,
  weighIns: 24,
  trendKgPerWeek: trend,
  observedTdeeKcal: observed && trend != null ? 2566 : null,
  formulaTdeeKcal: 2587,
  observedWeight: observed && trend != null ? 0.69 : null,
  reasons: observed ? const [] : const ['notEnoughCompleteDays'],
);
