import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/timed_sets.dart';
import '../../../domain/models/training/training_import_draft.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/german_date_time.dart';
import '../training/exercise_catalog_format.dart';

String screenshotsLabel(int count) =>
    count == 1 ? '1 Screenshot' : '$count Screenshots';

String plansLabel(int count) => count == 1 ? '1 Plan' : '$count Pläne';

String setsLabel(int count) => count == 1 ? '1 Satz' : '$count Sätze';

const importLimitReached =
    'Für heute sind alle 3 Importe verbraucht. Morgen geht es weiter.';

/// Stand des Tageskontingents; [remaining] ist `null`, wenn er unbekannt ist.
String remainingImportsLabel(int? remaining) => switch (remaining) {
  null => 'Bis zu 3 Importe am Tag',
  <= 0 => importLimitReached,
  1 => 'Heute noch 1 Import möglich',
  _ => 'Heute noch $remaining Importe möglich',
};

/// „Mo, 21. Dezember 2026“: immer mit Jahr, weil Trainings aus Screenshots
/// alt sein können.
String importedDayLabel(LocalDay day) =>
    '${germanWeekdayName(day.weekday).substring(0, 2)}, '
    '${day.day}. ${germanMonthName(day.month)} ${day.year}';

/// „3 Sätze · 80 kg × 8, 8, 7“, bei wechselndem Gewicht „80 × 8, 77,5 × 7 kg“.
/// Aufwärmsätze stehen in „Übung bearbeiten“.
String importedExerciseSummary(
  ImportedExercise item,
  WeightUnit unit, {
  required bool withWorkout,
}) {
  final kind = item.exercise?.exerciseType;
  final trained = kind == null || !withWorkout
      ? null
      : _trainedSets(item, kind, unit);
  return [setsLabel(item.workingSets), ?trained].join(' · ');
}

String? _trainedSets(
  ImportedExercise item,
  ExerciseKind kind,
  WeightUnit unit,
) {
  final sets = [
    for (final set in item.sets)
      if (!set.isWarmup) set.toLoggedSet('', kind),
  ];
  if (!kind.hasRepetitions) {
    final texts = [for (final set in sets) ?timedSetText(set, kind, unit)];
    return texts.isEmpty ? null : texts.join(', ');
  }
  return _repeatedSets([
    for (final set in sets)
      if (set.weightKg != null || set.repetitions != null) set,
  ], unit);
}

String? _repeatedSets(List<LoggedSet> shown, WeightUnit unit) {
  if (shown.isEmpty) return null;
  final weights = {for (final set in shown) set.weightKg};
  final repetitions = shown.map(_repetitions).join(', ');
  if (weights.length > 1) {
    final parts = [
      for (final set in shown) '${_weight(set, unit)} × ${_repetitions(set)}',
    ];
    return '${parts.join(', ')} ${unit.label}';
  }
  final weight = weights.first;
  return weight == null
      ? '$repetitions Wdh.'
      : '${formatWeight(weight, unit)} ${unit.label} × $repetitions';
}

String _repetitions(LoggedSet set) => set.repetitions?.toString() ?? '–';

String _weight(LoggedSet set, WeightUnit unit) =>
    set.weightKg == null ? '–' : formatWeight(set.weightKg!, unit);

String missingValuesLabel(int count) =>
    count == 1 ? '1 Wert fehlt' : '$count Werte fehlen';

const _similarLimit = 3;

/// Bis zu drei Übungen aus der Katalogsuche, deren Name die meisten Wörter von
/// [name] enthält; bei Gleichstand der kürzere Name.
List<CatalogExercise> similarExercises(
  Iterable<CatalogExercise> exercises,
  String name,
) {
  final words = name
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((word) => word.length >= 3)
      .toSet();
  final ranked = [
    for (final exercise in exercises)
      if (words.where((word) => matchesCatalogSearch(exercise, word)).length
          case final hits when hits > 0)
        (exercise: exercise, hits: hits),
  ];
  ranked.sort((a, b) {
    final byHits = b.hits.compareTo(a.hits);
    if (byHits != 0) return byHits;
    final byLength = a.exercise.name.length.compareTo(b.exercise.name.length);
    return byLength != 0
        ? byLength
        : a.exercise.name.compareTo(b.exercise.name);
  });
  return [for (final match in ranked.take(_similarLimit)) match.exercise];
}
