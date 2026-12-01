import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/nutrition/observed_expenditure.dart';

void main() {
  ObservedExpenditureWindow window({
    int completeDays = 26,
    int weighIns = 24,
    int? observed = 2566,
    int? formula = 2587,
    double? weight = 0.69,
    List<String> reasons = const [],
    String version = 'tdee-observed-v1',
  }) => ObservedExpenditureWindow(
    algorithmVersion: version,
    windowFrom: '2026-11-02',
    windowThrough: '2026-11-29',
    completeDays: completeDays,
    weighIns: weighIns,
    observedTdeeKcal: observed,
    formulaTdeeKcal: formula,
    observedWeight: weight,
    reasons: reasons,
  );

  group('Mischung', () {
    test('übernimmt Wert und Gewicht des Servers', () {
      final input = ObservedExpenditures.blendInput(window())!;

      expect(input.observedTdeeKcal, 2566);
      expect(input.observedWeight, 0.69);
      expect(input.windowFrom, '2026-11-02');
      expect(input.completeDays, 26);
    });

    test('ohne Formelwert des Servers gilt das Gewicht nach Tagen', () {
      // Der Server mischt ohne Formel mit 1; die App hat eine Formel.
      final input = ObservedExpenditures.blendInput(
        window(formula: null, weight: 1, completeDays: 21),
      )!;

      expect(input.observedWeight, closeTo(0.4, 1e-12));
      expect(ObservedExpenditures.weightFor(14), 0);
      expect(ObservedExpenditures.weightFor(28), closeTo(0.8, 1e-12));
      expect(ObservedExpenditures.weightFor(40), closeTo(0.8, 1e-12));
    });

    test('ohne beobachteten Wert oder bei anderer Version keine Mischung', () {
      expect(
        ObservedExpenditures.blendInput(window(observed: null, weight: null)),
        isNull,
      );
      expect(
        ObservedExpenditures.blendInput(window(version: 'tdee-observed-v2')),
        isNull,
      );
    });
  });

  group('Texte', () {
    test('Fenster und Gründe', () {
      expect(
        ObservedExpenditures.windowText(window()),
        '28 Tage, 26 vollständig, 24 Wiegungen',
      );
      expect(
        ObservedExpenditures.missingText(
          window(
            completeDays: 11,
            observed: null,
            reasons: const ['notEnoughCompleteDays', 'notEnoughWeighIns'],
          ),
        ),
        'Noch zu wenige vollständige Tage (11 von 14)',
      );
      expect(
        ObservedExpenditures.missingText(
          window(
            weighIns: 5,
            observed: null,
            reasons: const ['notEnoughWeighIns'],
          ),
        ),
        'Noch zu wenige Wiegungen (5 von 8)',
      );
    });

    test('Körperziel zeigt auf 10 kcal gerundet', () {
      expect(ObservedExpenditures.roundedKcalText(2566), '2.570 kcal');
      expect(ObservedExpenditures.roundedKcalText(2565), '2.570 kcal');
      expect(ObservedExpenditures.roundedKcalText(2564), '2.560 kcal');
    });
  });

  test('Mischung mit Ruhetag hält die Netto-Energie der Einheit', () {
    // Wie das Beispiel im Issue (Formel 2.600, beobachtet 2.400, Gewicht
    // 0,5): Der Gesamtumsatz verschiebt sich um die Hälfte der Differenz, der
    // Abstand zwischen Trainings- und Ruhetag bleibt.
    final input = EnergyCalculatorInput(
      person: EnergyPersonInput(
        sex: EnergySex.male,
        birthDate: DateTime(2004, 3, 10),
        onDate: DateTime(2026, 11, 30),
        heightCm: 180.9,
        weightKg: 80.47,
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
      target: const EnergyTargetInput(
        goal: EnergyGoal.gain,
        rate: EnergyRate.moderate,
      ),
    );
    final formula = EnergyCalculator.calculate(input);
    final observedKcal = formula.results.total.tdeeKcal - 200.0;

    final blended = EnergyCalculator.calculate(
      input,
      observed: EnergyObservedInput(
        windowFrom: '2026-11-02',
        windowThrough: '2026-11-29',
        completeDays: 25,
        weighIns: 20,
        observedTdeeKcal: observedKcal,
        observedWeight: 0.5,
      ),
    );

    final total = blended.results.total;
    final targets = blended.results.targets;
    final formulaTargets = formula.results.targets;
    expect(total.tdeeSource, 'blended');
    expect(total.formulaTdeeKcal, formula.results.total.tdeeKcal);
    expect(
      (total.tdeeKcal - (formula.results.total.tdeeKcal - 100)).abs(),
      lessThanOrEqualTo(1),
    );
    // Je Tag wird für sich gerundet; der Abstand bleibt bis auf 1 kcal.
    expect(
      (targets.trainingDayKcal -
              targets.restDayKcal! -
              (formulaTargets.trainingDayKcal - formulaTargets.restDayKcal!))
          .abs(),
      lessThanOrEqualTo(1),
    );
    expect(blended.formulaResults.toJson(), formula.results.toJson());
    expect(
      blended.observed!.blendedTdeeKcal,
      closeTo(blended.observed!.formulaTdeeKcal - 100, 0.5),
    );
  });
}
