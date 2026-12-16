import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/training_analysis.dart';
import 'package:gainer_mobile/domain/models/training/training_suggestion.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

WorkoutBlock _block(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'b1',
  sourceExerciseId: 'bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

const _increase = TrainingRecommendation(
  kind: RecommendationKind.increaseWeight,
  suggestedWeightKg: 92.5,
  suggestedRepetitions: 6,
  range: (low: 6, high: 12),
  weightStepKg: 2.5,
);

(double?, int?)? _values(LoggedSet? set) =>
    set == null ? null : (set.weightKg, set.repetitions);

void main() {
  group('suggestedPlaceholders', () {
    test('Arbeitssätze mit Höchstgewicht und ohne Vorwert bekommen den '
        'Vorschlag, Aufwärm- und Back-off-Sätze behalten ihren Vorwert', () {
      final block = _block(const [
        LoggedSet(setId: 'w', setType: SetType.warmup),
        LoggedSet(setId: 's1'),
        LoggedSet(setId: 's2'),
        LoggedSet(setId: 's3'),
        LoggedSet(setId: 's4'),
      ]);
      const previous = [
        LoggedSet(setId: 'ow', weightKg: 45, repetitions: 10),
        LoggedSet(setId: 'o1', weightKg: 90, repetitions: 12),
        LoggedSet(setId: 'o2', weightKg: 90, repetitions: 12),
        LoggedSet(setId: 'o3', weightKg: 70, repetitions: 15),
      ];

      final shown = suggestedPlaceholders(block, previous, _increase);

      expect(shown.map(_values), [
        (45, 10),
        (92.5, 6),
        (92.5, 6),
        (70, 15),
        (92.5, 6),
      ]);
      expect(shown[1]!.setId, 's1');
    });

    test('fehlt ein Teil des Vorschlags, bleibt dort der Vorwert', () {
      const deload = TrainingRecommendation(
        kind: RecommendationKind.deload,
        suggestedWeightKg: 120,
        weightChangePercent: -11.11,
      );
      final shown = suggestedPlaceholders(
        _block(const [LoggedSet(setId: 's1')]),
        const [LoggedSet(setId: 'o1', weightKg: 135, repetitions: 5)],
        deload,
      );

      expect(shown.map(_values), [(120, 5)]);
    });

    test('ohne Empfehlung oder bei „Reiz wechseln“ bleiben die Vorwerte', () {
      final block = _block(const [
        LoggedSet(setId: 's1'),
        LoggedSet(setId: 's2'),
      ]);
      const previous = [LoggedSet(setId: 'o1', weightKg: 90, repetitions: 12)];
      const change = TrainingRecommendation(
        kind: RecommendationKind.changeStimulus,
      );

      for (final recommendation in [null, change]) {
        final shown = suggestedPlaceholders(block, previous, recommendation);
        expect(shown.map(_values), [(90, 12), null]);
      }
    });
  });

  group('suggestionHintFor', () {
    test('Halten nennt den Wert wie „Gewicht halten“ und die Begründung je '
        'Grund und Ziel, in lb mit lb-Wert', () {
      const inRange = TrainingRecommendation(
        kind: RecommendationKind.hold,
        suggestedWeightKg: 60,
        suggestedRepetitions: 8,
        range: (low: 6, high: 12),
        hold: (goal: BodyGoalKind.cut, reason: HoldReason.inRange),
      );
      const decline = TrainingRecommendation(
        kind: RecommendationKind.hold,
        suggestedWeightKg: 25,
        suggestedRepetitions: 10,
        hold: (goal: BodyGoalKind.maintain, reason: HoldReason.slightDecline),
      );

      final cut = suggestionHintFor(inRange, WeightUnit.kg)!;
      final maintain = suggestionHintFor(decline, WeightUnit.kg)!;
      final pounds = suggestionHintFor(inRange, WeightUnit.lbs)!;

      expect(
        '${cut.value} · ${cut.reason}',
        'Vorschlag: 60 kg × 8 · Im Cut: halten. Mehr Wdh. sind ein Plus.',
      );
      expect(
        '${maintain.value} · ${maintain.reason}',
        'Vorschlag: 25 kg × 10 · Im Erhalt ist ein leichter Rückgang normal.',
      );
      expect(
        pounds.value,
        'Vorschlag: ${formatWeight(60, WeightUnit.lbs)} lbs × 8',
      );
      final block = _block(const [LoggedSet(setId: 's1')]);
      expect(suggestedPlaceholders(block, const [null], inRange).map(_values), [
        (60, 8),
      ]);
    });

    test('in lb zeigt der Hinweis lb-Werte', () {
      final hint = suggestionHintFor(_increase, WeightUnit.lbs)!;

      expect(
        hint.value,
        'Vorschlag: ${formatWeight(92.5, WeightUnit.lbs)} lbs × 6',
      );
      expect(hint.semanticsLabel, contains('Pfund mal 6'));
    });

    test('Reiz wechseln zeigt nur den Empfehlungstext, ohne Empfehlung '
        'gibt es keinen Hinweis', () {
      const change = TrainingRecommendation(
        kind: RecommendationKind.changeStimulus,
        sessionsSinceBest: 4,
      );
      final hint = suggestionHintFor(change, WeightUnit.kg)!;

      expect(hint.value, isNull);
      expect(hint.reason, change.text());
      expect(suggestionHintFor(null, WeightUnit.kg), isNull);
    });
  });
}
