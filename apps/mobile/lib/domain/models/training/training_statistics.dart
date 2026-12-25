import '../body/body_tracking.dart';
import 'exercise_catalog_model.dart';
import 'timed_sets.dart';
import 'workout_model.dart';
import 'workout_rules.dart';

/// Liefert das lokale Kalenderdatum (`YYYY-MM-DD`) zu einem UTC-Zeitpunkt.
typedef LocalDayOf = String Function(DateTime instant);

/// Gerätezeitzone, wie bei der Auswertung der Körpermessungen.
String deviceLocalDay(DateTime instant) => formatCalendarDay(instant.toLocal());

String formatCalendarDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Wiederholungszahlen, für die je Übung das maximale Gewicht ausgewiesen wird.
const repetitionRecordThresholds = [1, 3, 5, 8, 10, 12];

enum RecordKind {
  maxWeight,
  estimatedOneRepMax,
  volume,
  maxRepetitions,

  /// Höchstes Gewicht eines Satzes auf Zeit oder Strecke, ohne Körpergewicht.
  maxLoad,

  /// Längste Zeit eines Satzes in Sekunden.
  maxDuration,

  /// Weiteste Strecke eines Satzes in Metern.
  maxDistance,
}

/// So viele Einheiten der achten Nachkommastelle ergeben 1. Feiner werden
/// Werte nicht unterschieden: 1,005 liegt als `double` knapp unter der
/// Rundungsgrenze, 40 × 1,3 knapp neben 52. Der Server rechnet mit `decimal`.
const _unitsPerOne = 100000000;
const _unitsPerHundredth = _unitsPerOne ~/ 100;

/// [value] in Einheiten der achten Nachkommastelle, für Vergleiche.
int _toUnits(double value) => (value * _unitsPerOne).round();

/// Vergleicht Kennzahlen auf acht Nachkommastellen, damit rechnerisch gleiche
/// Werte wie das 1RM von 40 kg × 4 und 42,5 kg × 2 auch als `double` gleich sind.
int compareStatisticsValues(double a, double b) =>
    _toUnits(a).compareTo(_toUnits(b));

/// [value] in ganzen Hundertsteln, kaufmännisch gerundet.
int _toHundredths(double value) {
  final hundredths =
      (_toUnits(value.abs()) + _unitsPerHundredth ~/ 2) ~/ _unitsPerHundredth;
  return value < 0 ? -hundredths : hundredths;
}

/// Kaufmännische Rundung auf zwei Nachkommastellen wie `RoundForOutput` des
/// Servers.
double roundToTwoDecimals(double value) => _toHundredths(value) / 100;

/// Epley: Gewicht × (1 + Wiederholungen / 30). Eine Wiederholung ist das Gewicht
/// selbst. Ungerundet, weil Prozentwerte darauf aufbauen; Gleichstand prüft
/// [compareStatisticsValues].
double epleyOneRepMaxKg(double weightKg, int repetitions) {
  if (repetitions <= 0) return 0;
  if (repetitions == 1) return weightKg;
  return weightKg * (30 + repetitions) / 30;
}

/// Effektives Gewicht eines Satzes. Assistierte Übungen ziehen das
/// Unterstützungsgewicht vom Körpergewicht ab und gehen nicht unter 0.
double effectiveWeightKg({
  required ExerciseKind kind,
  required double? weightKg,
  required double bodyweightFactor,
  required double weightFactor,
  required double? bodyweightKg,
}) {
  final bodyweightPart = (bodyweightKg ?? 0) * bodyweightFactor;
  if (kind == ExerciseKind.assisted) {
    final remaining = bodyweightPart - (weightKg ?? 0);
    return remaining < 0 ? 0 : remaining;
  }
  return (weightKg ?? 0) * weightFactor + bodyweightPart;
}

/// Jüngster Check-in mit lokalem Datum am oder vor dem lokalen Starttag.
/// Bei gleichem Datum gewinnt der Eintrag weiter hinten in der Liste.
double? bodyweightForWorkout(
  Workout workout,
  List<DailyCheckIn> checkIns, {
  LocalDayOf localDayOf = deviceLocalDay,
}) => bodyweightOn(workout.startedAtUtc, checkIns, localDayOf: localDayOf);

/// Wie [bodyweightForWorkout] für eine Einheit, die um [startedAtUtc] begann.
double? bodyweightOn(
  DateTime startedAtUtc,
  List<DailyCheckIn> checkIns, {
  LocalDayOf localDayOf = deviceLocalDay,
}) {
  final startDay = localDayOf(startedAtUtc);
  DailyCheckIn? latest;
  for (final checkIn in checkIns) {
    if (checkIn.localDate.compareTo(startDay) > 0) continue;
    if (latest == null || checkIn.localDate.compareTo(latest.localDate) >= 0) {
      latest = checkIn;
    }
  }
  return latest?.weightKg;
}

class SetResult {
  const SetResult({
    required this.set,
    required this.effectiveWeightKg,
    required this.repetitions,
  });

  final LoggedSet set;
  final double effectiveWeightKg;
  final int repetitions;

  double get volumeKg => effectiveWeightKg * repetitions;

  double get estimatedOneRepMaxKg =>
      epleyOneRepMaxKg(effectiveWeightKg, repetitions);
}

/// Kennzahlen eines Blocks (Übung) in einem Training. Nur erfasste Sätze fließen
/// ein. [sets] und alle Kennzahlen daraus gelten nur für Sätze in
/// Wiederholungen; Sätze auf Zeit oder Strecke stehen in [timedSets].
class ExerciseStats {
  const ExerciseStats({
    required this.workoutId,
    required this.workoutExerciseId,
    required this.sourceExerciseId,
    required this.sets,
    required this.bodyweightKg,
    required this.bodyweightMissing,
    this.timedSets = const [],
  });

  final String workoutId;
  final String workoutExerciseId;
  final String sourceExerciseId;
  final List<SetResult> sets;
  final List<TimedSetResult> timedSets;
  final double? bodyweightKg;

  /// Körpergewicht fehlt, obwohl die Übung einen Körpergewichtsanteil hat.
  final bool bodyweightMissing;

  int get setCount => sets.length + timedSets.length;

  int get totalRepetitions => sets.fold(0, (sum, set) => sum + set.repetitions);

  int get maxRepetitions =>
      sets.fold(0, (max, set) => set.repetitions > max ? set.repetitions : max);

  double get volumeKg => sets.fold<double>(0, (sum, set) => sum + set.volumeKg);

  double? get maxWeightKg =>
      _maxOrNull(sets.map((set) => set.effectiveWeightKg));

  double? get averageWeightKg {
    if (sets.isEmpty) return null;
    final reps = totalRepetitions;
    return reps == 0 ? 0 : volumeKg / reps;
  }

  double? get estimatedOneRepMaxKg =>
      _maxOrNull(sets.map((set) => set.estimatedOneRepMaxKg));

  /// Satz mit dem höchsten geschätzten 1RM; bei Gleichstand der erste.
  SetResult? get bestSet {
    SetResult? best;
    for (final set in sets) {
      if (best == null ||
          compareStatisticsValues(
                set.estimatedOneRepMaxKg,
                best.estimatedOneRepMaxKg,
              ) >
              0) {
        best = set;
      }
    }
    return best;
  }
}

/// Ein erfasster Satz auf Zeit oder Strecke mit seinen Kennzahlen.
class TimedSetResult {
  const TimedSetResult({
    required this.set,
    required this.kind,
    required this.values,
  });

  final LoggedSet set;
  final ExerciseKind kind;
  final TimedSet values;
}

class RecordEvent {
  const RecordEvent({required this.workoutId, required this.value});

  final String workoutId;
  final double value;
}

/// Rekordverläufe einer Übung über alle beendeten, nicht gelöschten Trainings.
class ExerciseRecords {
  const ExerciseRecords({required this.events, required this.repRecords});

  /// Rekorde je Art, chronologisch.
  final Map<RecordKind, List<RecordEvent>> events;

  List<RecordEvent> get maxWeight => eventsOf(RecordKind.maxWeight);
  List<RecordEvent> get estimatedOneRepMax =>
      eventsOf(RecordKind.estimatedOneRepMax);
  List<RecordEvent> get volume => eventsOf(RecordKind.volume);
  List<RecordEvent> get maxRepetitions => eventsOf(RecordKind.maxRepetitions);

  /// Maximales Gewicht je Wiederholungszahl aus [repetitionRecordThresholds]; `null` ohne passenden Satz.
  final Map<int, double?> repRecords;

  List<RecordEvent> eventsOf(RecordKind kind) => events[kind] ?? const [];
}

class BestSet {
  const BestSet({required this.sourceExerciseId, required this.set});

  final String sourceExerciseId;
  final SetResult set;
}

class NewRecord {
  const NewRecord({
    required this.sourceExerciseId,
    required this.kind,
    required this.value,
  });

  final String sourceExerciseId;
  final RecordKind kind;
  final double value;
}

/// Richtung gegenüber dem letzten Mal: 1RM, bei Gleichstand Gewicht, dann
/// Wiederholungen.
enum ComparisonTrend { up, down, same }

/// Bester Satz einer Übung in einem Training für den Vergleich; effektives
/// Gewicht und 1RM kaufmännisch auf zwei Stellen in kg gerundet.
class ComparedSet {
  ComparedSet(this.set)
    : weightKg = roundToTwoDecimals(set.effectiveWeightKg),
      estimatedOneRepMaxKg = roundToTwoDecimals(set.estimatedOneRepMaxKg);

  /// Ungerundeter Satz, Grundlage der Anzeige in anderen Einheiten.
  final SetResult set;
  final double weightKg;
  final double estimatedOneRepMaxKg;

  int get repetitions => set.repetitions;
}

/// Bester Satz des letzten Trainings, in dem die Übung einen erfassten Satz
/// hatte.
class PreviousBest {
  const PreviousBest({
    required this.workoutId,
    required this.startedAtUtc,
    required this.best,
  });

  final String workoutId;
  final DateTime startedAtUtc;
  final ComparedSet best;
}

/// Vergleich einer Übung mit dem letzten Mal (#1149).
class ExerciseComparison {
  const ExerciseComparison({
    required this.sourceExerciseId,
    required this.best,
    this.previous,
    this.weightChangeKg,
    this.repetitionsChange,
    this.trend,
  });

  final String sourceExerciseId;
  final ComparedSet best;

  /// `null` beim ersten Mal.
  final PreviousBest? previous;

  /// Änderungen und Richtung fehlen ohne [previous] und wenn das
  /// Körpergewicht in genau einem der beiden Trainings fehlt.
  final double? weightChangeKg;
  final int? repetitionsChange;
  final ComparisonTrend? trend;
}

/// Bester Satz des letzten Trainings, in dem die Übung in derselben Messart
/// erfasst wurde.
class PreviousTimedBest {
  const PreviousTimedBest({
    required this.workoutId,
    required this.startedAtUtc,
    required this.best,
  });

  final String workoutId;
  final DateTime startedAtUtc;
  final TimedSetResult best;
}

/// Vergleich einer Übung auf Zeit oder Strecke mit dem letzten Mal (#1189).
class TimedComparison {
  const TimedComparison({
    required this.sourceExerciseId,
    required this.best,
    this.previous,
    this.loadChangeKg,
    this.durationChangeSeconds,
    this.distanceChangeMeters,
    this.trend,
  });

  final String sourceExerciseId;
  final TimedSetResult best;

  /// `null` beim ersten Mal in dieser Messart.
  final PreviousTimedBest? previous;

  /// Änderungen und Richtung fehlen ohne [previous] und wenn nur einer der
  /// beiden Sätze eine Strecke hat.
  final double? loadChangeKg;
  final int? durationChangeSeconds;
  final int? distanceChangeMeters;
  final ComparisonTrend? trend;
}

/// Vergleiche eines Trainings mit dem letzten Mal, getrennt nach Sätzen in
/// Wiederholungen und auf Zeit oder Strecke.
typedef LastTimeComparisons = ({
  List<ExerciseComparison> repetitions,
  List<TimedComparison> timed,
});

class TrainingSummary {
  const TrainingSummary({
    required this.duration,
    required this.setCount,
    required this.totalRepetitions,
    required this.volumeKg,
    required this.bestSets,
    required this.newRecords,
    required this.lastTime,
  });

  final Duration duration;
  final int setCount;
  final int totalRepetitions;
  final double volumeKg;
  final List<BestSet> bestSets;
  final List<NewRecord> newRecords;

  final LastTimeComparisons lastTime;

  /// Je Übung mit erfasstem Satz einmal, in Trainingsreihenfolge.
  List<ExerciseComparison> get comparisons => lastTime.repetitions;

  /// Dasselbe für Sätze auf Zeit oder Strecke, je Messart einmal.
  List<TimedComparison> get timedComparisons => lastTime.timed;
}

class WorkoutCounts {
  const WorkoutCounts({required this.total, required this.thisWeek});

  /// Beendete, nicht gelöschte Trainings.
  final int total;

  /// Davon mit lokalem Starttag in der laufenden Woche (Montag bis Sonntag).
  final int thisWeek;
}

/// Kennzahlen je Block eines Trainings. Warmups bleiben ohne [includeWarmups] außen vor.
List<ExerciseStats> workoutExerciseStats(
  Workout workout, {
  required List<DailyCheckIn> checkIns,
  required List<CatalogExercise> catalog,
  LocalDayOf localDayOf = deviceLocalDay,
  bool includeWarmups = false,
}) => blockStatsOf(
  workout,
  bodyweightKg: bodyweightForWorkout(workout, checkIns, localDayOf: localDayOf),
  catalogById: catalogIndex(catalog),
  includeWarmups: includeWarmups,
);

/// Wie [workoutExerciseStats] mit schon bestimmtem Körpergewicht und einem
/// einmal gebauten Katalogindex ([catalogIndex]), für Schleifen über viele
/// Trainings.
List<ExerciseStats> blockStatsOf(
  Workout workout, {
  required double? bodyweightKg,
  required Map<String, CatalogExercise> catalogById,
  bool includeWarmups = false,
}) => [
  for (final block in workout.exercises)
    _blockStats(
      workout,
      block,
      bodyweightKg: bodyweightKg,
      catalogById: catalogById,
      includeWarmups: includeWarmups,
    ),
];

/// Kennzahlen je Training und Übung (`sourceExerciseId`), chronologisch. Nur
/// beendete, nicht gelöschte Trainings; Trainings ohne gezählten Satz fehlen.
/// Grundlage für Rekorde und die Übungsstatistik, damit die Formeln nur hier leben.
Map<String, List<ExerciseWorkoutTotals>> exerciseTotalsPerWorkout(
  List<Workout> workouts, {
  required List<DailyCheckIn> checkIns,
  required List<CatalogExercise> catalog,
  LocalDayOf localDayOf = deviceLocalDay,
  bool includeWarmups = false,
}) {
  final history = _exerciseHistory(
    workouts,
    checkIns: checkIns,
    catalog: catalog,
    localDayOf: localDayOf,
    includeWarmups: includeWarmups,
  );
  return {
    for (final entry in history.entries)
      if (entry.value.isNotEmpty) entry.key: entry.value,
  };
}

/// Rekordverläufe je Übung (`sourceExerciseId`). Nur beendete, nicht gelöschte Trainings.
Map<String, ExerciseRecords> exerciseRecords(
  List<Workout> workouts, {
  required List<DailyCheckIn> checkIns,
  required List<CatalogExercise> catalog,
  LocalDayOf localDayOf = deviceLocalDay,
  bool includeWarmups = false,
}) {
  final history = _exerciseHistory(
    workouts,
    checkIns: checkIns,
    catalog: catalog,
    localDayOf: localDayOf,
    includeWarmups: includeWarmups,
  );
  return {
    for (final entry in history.entries) entry.key: _recordsFor(entry.value),
  };
}

/// Alle Übungen der beendeten Trainings, auch ohne gezählten Satz (leere Liste).
Map<String, List<ExerciseWorkoutTotals>> _exerciseHistory(
  List<Workout> workouts, {
  required List<DailyCheckIn> checkIns,
  required List<CatalogExercise> catalog,
  required LocalDayOf localDayOf,
  required bool includeWarmups,
}) {
  final catalogById = catalogIndex(catalog);
  final history = <String, List<ExerciseWorkoutTotals>>{};
  for (final workout in _finishedChronological(workouts)) {
    final stats = blockStatsOf(
      workout,
      bodyweightKg: bodyweightForWorkout(
        workout,
        checkIns,
        localDayOf: localDayOf,
      ),
      catalogById: catalogById,
      includeWarmups: includeWarmups,
    );
    final byExercise = <String, List<(WorkoutBlock, ExerciseStats)>>{};
    for (final (index, block) in workout.exercises.indexed) {
      byExercise.putIfAbsent(block.sourceExerciseId, () => []).add((
        block,
        stats[index],
      ));
    }
    for (final MapEntry(key: id, value: blocks) in byExercise.entries) {
      final entries = history.putIfAbsent(id, () => []);
      if (_totalsOf(workout, blocks) case final totals?) entries.add(totals);
    }
  }
  return history;
}

/// Kennzahlen einer Übung über alle ihre Blöcke in [workout]; `null` ohne
/// gezählten Satz.
ExerciseWorkoutTotals? _totalsOf(
  Workout workout,
  List<(WorkoutBlock, ExerciseStats)> blocks,
) {
  final counted = [
    for (final entry in blocks)
      if (entry.$2.setCount > 0) entry,
  ];
  if (counted.isEmpty) return null;
  SetResult? best;
  for (final (_, stats) in counted) {
    if (stats.bestSet case final candidate?) {
      best = _betterSet(best, candidate);
    }
  }
  return ExerciseWorkoutTotals(
    workoutId: workout.workoutId,
    startedAtUtc: workout.startedAtUtc,
    exerciseName: counted.last.$1.exerciseNameSnapshot,
    sets: [for (final (_, stats) in counted) ...stats.sets],
    timedSets: [for (final (_, stats) in counted) ...stats.timedSets],
    best: best,
    bodyweightMissing: counted.any(
      (entry) => entry.$2.sets.isNotEmpty && entry.$2.bodyweightMissing,
    ),
  );
}

/// Zusammenfassung eines beendeten Trainings. [history] darf das Training selbst enthalten.
TrainingSummary summarizeTraining(
  Workout workout, {
  required List<Workout> history,
  required List<DailyCheckIn> checkIns,
  required List<CatalogExercise> catalog,
  LocalDayOf localDayOf = deviceLocalDay,
  bool includeWarmups = false,
}) {
  final endedAt = workout.endedAtUtc;
  if (endedAt == null || workout.deletedAtUtc != null) {
    throw ArgumentError.value(
      workout,
      'workout',
      'Nur beendete, nicht gelöschte Trainings können zusammengefasst werden.',
    );
  }

  final stats = workoutExerciseStats(
    workout,
    checkIns: checkIns,
    catalog: catalog,
    localDayOf: localDayOf,
    includeWarmups: includeWarmups,
  );
  final performed = _exerciseHistory(
    [
      for (final other in history)
        if (other.workoutId != workout.workoutId) other,
      workout,
    ],
    checkIns: checkIns,
    catalog: catalog,
    localDayOf: localDayOf,
    includeWarmups: includeWarmups,
  );
  final exerciseIds = {for (final stat in stats) stat.sourceExerciseId};

  return TrainingSummary(
    duration: endedAt.difference(workout.startedAtUtc),
    setCount: stats.fold(0, (sum, stat) => sum + stat.setCount),
    totalRepetitions: stats.fold(0, (sum, stat) => sum + stat.totalRepetitions),
    volumeKg: stats.fold<double>(0, (sum, stat) => sum + stat.volumeKg),
    bestSets: _bestSetsOf(stats),
    newRecords: _newRecordsOf(workout, exerciseIds, performed),
    lastTime: (
      repetitions: [
        for (final id in exerciseIds)
          ?_comparisonOf(workout, id, performed[id]!),
      ],
      timed: [
        for (final id in exerciseIds)
          ..._timedComparisonsOf(workout, id, performed[id]!),
      ],
    ),
  );
}

List<BestSet> _bestSetsOf(List<ExerciseStats> stats) => [
  for (final stat in stats)
    if (stat.bestSet != null)
      BestSet(sourceExerciseId: stat.sourceExerciseId, set: stat.bestSet!),
];

List<NewRecord> _newRecordsOf(
  Workout workout,
  Set<String> exerciseIds,
  Map<String, List<ExerciseWorkoutTotals>> history,
) {
  final newRecords = <NewRecord>[];
  for (final exerciseId in exerciseIds) {
    final records = _recordsFor(history[exerciseId]!);
    for (final kind in RecordKind.values) {
      for (final event in records.eventsOf(kind)) {
        if (event.workoutId == workout.workoutId) {
          newRecords.add(
            NewRecord(
              sourceExerciseId: exerciseId,
              kind: kind,
              value: event.value,
            ),
          );
        }
      }
    }
  }
  return newRecords;
}

/// Vergleicht die Übung in [workout] mit dem letzten Eintrag davor in ihrem
/// Verlauf [entries], der einen Satz in Wiederholungen hat; `null` ohne solchen
/// Satz in [workout]. Beide Seiten werden erst gerundet, dann verglichen und
/// abgezogen.
ExerciseComparison? _comparisonOf(
  Workout workout,
  String exerciseId,
  List<ExerciseWorkoutTotals> entries,
) {
  final index = entries.indexWhere(
    (entry) => entry.workoutId == workout.workoutId,
  );
  final now = index < 0 ? null : entries[index].best;
  if (now == null) return null;
  final best = ComparedSet(now);
  final before = _lastBefore(entries, index, (entry) => entry.best != null);
  if (before == null) {
    return ExerciseComparison(sourceExerciseId: exerciseId, best: best);
  }
  final previous = PreviousBest(
    workoutId: before.workoutId,
    startedAtUtc: before.startedAtUtc,
    best: ComparedSet(before.best!),
  );
  if (before.bodyweightMissing != entries[index].bodyweightMissing) {
    return ExerciseComparison(
      sourceExerciseId: exerciseId,
      best: best,
      previous: previous,
    );
  }
  return ExerciseComparison(
    sourceExerciseId: exerciseId,
    best: best,
    previous: previous,
    weightChangeKg: roundToTwoDecimals(best.weightKg - previous.best.weightKg),
    repetitionsChange: best.repetitions - previous.best.repetitions,
    trend: _trendOf(best, previous.best),
  );
}

/// Jüngster Eintrag vor [index], der [matches] erfüllt.
ExerciseWorkoutTotals? _lastBefore(
  List<ExerciseWorkoutTotals> entries,
  int index,
  bool Function(ExerciseWorkoutTotals entry) matches,
) {
  for (var i = index - 1; i >= 0; i--) {
    if (matches(entries[i])) return entries[i];
  }
  return null;
}

/// Je Messart dieses Trainings ein Vergleich mit dem letzten Eintrag davor in
/// derselben Messart.
List<TimedComparison> _timedComparisonsOf(
  Workout workout,
  String exerciseId,
  List<ExerciseWorkoutTotals> entries,
) {
  final index = entries.indexWhere(
    (entry) => entry.workoutId == workout.workoutId,
  );
  if (index < 0) return const [];
  final measures = {
    for (final set in entries[index].timedSets) set.values.measure,
  };
  return [
    for (final measure in measures)
      _timedComparison(
        exerciseId,
        entries[index].bestTimed(measure)!,
        _lastBefore(
          entries,
          index,
          (entry) => entry.bestTimed(measure) != null,
        ),
      ),
  ];
}

TimedComparison _timedComparison(
  String exerciseId,
  TimedSetResult now,
  ExerciseWorkoutTotals? last,
) {
  final before = last?.bestTimed(now.values.measure);
  if (last == null || before == null) {
    return TimedComparison(sourceExerciseId: exerciseId, best: now);
  }
  final previous = PreviousTimedBest(
    workoutId: last.workoutId,
    startedAtUtc: last.startedAtUtc,
    best: before,
  );
  final distance = now.values.distanceMeters;
  final distanceBefore = before.values.distanceMeters;
  if ((distance == null) != (distanceBefore == null)) {
    return TimedComparison(
      sourceExerciseId: exerciseId,
      best: now,
      previous: previous,
    );
  }
  final load = roundToTwoDecimals(
    roundToTwoDecimals(now.values.loadKg ?? 0) -
        roundToTwoDecimals(before.values.loadKg ?? 0),
  );
  final distanceChange = _difference(distance, distanceBefore);
  final durationChange = _difference(
    now.values.durationSeconds,
    before.values.durationSeconds,
  );
  var order = load.compareTo(0);
  if (order == 0) order = (distanceChange ?? 0).compareTo(0);
  if (order == 0) order = (durationChange ?? 0).compareTo(0);
  return TimedComparison(
    sourceExerciseId: exerciseId,
    best: now,
    previous: previous,
    loadChangeKg: load,
    distanceChangeMeters: distanceChange,
    durationChangeSeconds: durationChange,
    trend: _trendOfOrder(order),
  );
}

int? _difference(int? now, int? before) =>
    now == null || before == null ? null : now - before;

ComparisonTrend _trendOfOrder(int order) {
  if (order == 0) return ComparisonTrend.same;
  return order > 0 ? ComparisonTrend.up : ComparisonTrend.down;
}

ComparisonTrend _trendOf(ComparedSet now, ComparedSet before) {
  var order = now.estimatedOneRepMaxKg.compareTo(before.estimatedOneRepMaxKg);
  if (order == 0) order = now.weightKg.compareTo(before.weightKg);
  if (order == 0) order = now.repetitions.compareTo(before.repetitions);
  return _trendOfOrder(order);
}

/// Der bessere der beiden Sätze; bei Gleichstand bleibt [current].
SetResult _betterSet(SetResult? current, SetResult candidate) =>
    current == null || _compareSets(candidate, current) > 0
    ? candidate
    : current;

/// Ordnung des besten Satzes: 1RM, dann Gewicht, dann Wiederholungen.
int _compareSets(SetResult a, SetResult b) {
  final byOneRepMax = compareStatisticsValues(
    a.estimatedOneRepMaxKg,
    b.estimatedOneRepMaxKg,
  );
  if (byOneRepMax != 0) return byOneRepMax;
  final byWeight = compareStatisticsValues(
    a.effectiveWeightKg,
    b.effectiveWeightKg,
  );
  return byWeight != 0 ? byWeight : a.repetitions.compareTo(b.repetitions);
}

/// Zähler „n. Training · m. diese Woche“. Woche = Montag bis Sonntag, lokal.
WorkoutCounts workoutCounts(
  List<Workout> workouts, {
  required DateTime now,
  LocalDayOf localDayOf = deviceLocalDay,
}) {
  final finished = workouts.where(isCountedWorkout).toList();
  final today = _parseCalendarDay(localDayOf(now));
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final sunday = monday.add(const Duration(days: 6));
  final firstDay = formatCalendarDay(monday);
  final lastDay = formatCalendarDay(sunday);

  var thisWeek = 0;
  for (final workout in finished) {
    final day = localDayOf(workout.startedAtUtc);
    if (day.compareTo(firstDay) >= 0 && day.compareTo(lastDay) <= 0) {
      thisWeek++;
    }
  }
  return WorkoutCounts(total: finished.length, thisWeek: thisWeek);
}

/// Kennzahlen eines Trainings für eine Übung. Mehrere Blöcke derselben Übung
/// im Training sind zusammengefasst. Enthält nur erfasste Sätze.
class ExerciseWorkoutTotals {
  const ExerciseWorkoutTotals({
    required this.workoutId,
    required this.startedAtUtc,
    required this.exerciseName,
    required this.sets,
    required this.best,
    required this.bodyweightMissing,
    this.timedSets = const [],
  });

  final String workoutId;
  final DateTime startedAtUtc;

  /// Name aus dem jüngsten Block dieser Übung im Training.
  final String exerciseName;
  final List<SetResult> sets;

  /// Sätze auf Zeit oder Strecke; [sets] und Volumen, Wiederholungen und 1RM
  /// daraus gelten nur für Sätze in Wiederholungen.
  final List<TimedSetResult> timedSets;

  /// Bester Satz über alle Blöcke der Übung: höchstes 1RM, dann Gewicht, dann
  /// Wiederholungen, wie `TrainingStatistics.BestOf` auf dem Server. `null`,
  /// wenn das Training die Übung nur auf Zeit oder Strecke enthält.
  final SetResult? best;

  /// Mindestens ein Block dieser Übung hat keinen Körpergewichtswert, obwohl er nötig wäre.
  final bool bodyweightMissing;

  int get setCount => sets.length + timedSets.length;

  int get maxRepetitions =>
      sets.fold(0, (max, set) => set.repetitions > max ? set.repetitions : max);

  double get volumeKg => sets.fold<double>(0, (sum, set) => sum + set.volumeKg);

  double? get maxWeightKg =>
      _maxOrNull(sets.map((set) => set.effectiveWeightKg));

  double? get estimatedOneRepMaxKg =>
      _maxOrNull(sets.map((set) => set.estimatedOneRepMaxKg));

  double? get maxLoadKg => _maxTimed((values) => values.loadKg);

  double? get maxDurationSeconds =>
      _maxTimed((values) => values.durationSeconds?.toDouble());

  double? get maxDistanceMeters =>
      _maxTimed((values) => values.distanceMeters?.toDouble());

  double? _maxTimed(double? Function(TimedSet values) value) =>
      _maxOrNull([for (final set in timedSets) ?value(set.values)]);

  /// Bester Satz einer Messart nach [bestTimedSet].
  TimedSetResult? bestTimed(SetMeasure measure) {
    final results = [
      for (final set in timedSets)
        if (set.values.measure == measure) set,
    ];
    final best = bestTimedSet([
      for (final set in results) set.values,
    ], compareStatisticsValues);
    for (final set in results) {
      if (identical(set.values, best)) return set;
    }
    return null;
  }
}

ExerciseRecords _recordsFor(List<ExerciseWorkoutTotals> entries) =>
    ExerciseRecords(
      events: {
        for (final kind in RecordKind.values)
          kind: _strictRecords([
            for (final entry in entries)
              if (_recordValueOf(entry, kind) case final value?)
                RecordEvent(workoutId: entry.workoutId, value: value),
          ]),
      },
      repRecords: _repRecordsOf([for (final entry in entries) ...entry.sets]),
    );

/// Wert eines Trainings für eine Rekordart; `null` ohne passenden Satz.
double? _recordValueOf(ExerciseWorkoutTotals entry, RecordKind kind) =>
    switch (kind) {
      RecordKind.maxWeight => entry.maxWeightKg,
      RecordKind.estimatedOneRepMax => entry.estimatedOneRepMaxKg,
      RecordKind.volume => entry.sets.isEmpty ? null : entry.volumeKg,
      RecordKind.maxRepetitions =>
        entry.sets.isEmpty ? null : entry.maxRepetitions.toDouble(),
      RecordKind.maxLoad => entry.maxLoadKg,
      RecordKind.maxDuration => entry.maxDurationSeconds,
      RecordKind.maxDistance => entry.maxDistanceMeters,
    };

Map<int, double?> _repRecordsOf(List<SetResult> sets) => {
  for (final threshold in repetitionRecordThresholds)
    threshold: _maxOrNull([
      for (final set in sets)
        if (set.repetitions >= threshold) set.effectiveWeightKg,
    ]),
};

/// Ein Wert ist nur dann ein Rekord, wenn er den bisherigen Bestwert strikt übertrifft.
List<RecordEvent> _strictRecords(List<RecordEvent> chronological) {
  final events = <RecordEvent>[];
  double? best;
  for (final event in chronological) {
    if (best == null || compareStatisticsValues(event.value, best) > 0) {
      events.add(event);
      best = event.value;
    }
  }
  return events;
}

ExerciseStats _blockStats(
  Workout workout,
  WorkoutBlock block, {
  required double? bodyweightKg,
  required Map<String, CatalogExercise> catalogById,
  required bool includeWarmups,
}) {
  final kind = block.exerciseTypeSnapshot;
  final exercise = catalogById[block.sourceExerciseId];
  final bodyweightFactor =
      exercise?.bodyweightFactor ?? _defaultBodyweightFactor(kind);
  final weightFactor = exercise?.weightFactor ?? 1;

  final sets = <SetResult>[];
  final timedSets = <TimedSetResult>[];
  for (final set in block.sets) {
    if (!includeWarmups && set.setType == SetType.warmup) continue;
    if (!isSetRecorded(set, kind)) continue;
    if (!kind.hasRepetitions) {
      timedSets.add(
        TimedSetResult(
          set: set,
          kind: kind,
          values: TimedSet.of(set, kind, weightFactor),
        ),
      );
      continue;
    }
    sets.add(
      SetResult(
        set: set,
        effectiveWeightKg: effectiveWeightKg(
          kind: kind,
          weightKg: set.weightKg,
          bodyweightFactor: bodyweightFactor,
          weightFactor: weightFactor,
          bodyweightKg: bodyweightKg,
        ),
        repetitions: set.repetitions ?? 0,
      ),
    );
  }

  return ExerciseStats(
    workoutId: workout.workoutId,
    workoutExerciseId: block.workoutExerciseId,
    sourceExerciseId: block.sourceExerciseId,
    sets: sets,
    timedSets: timedSets,
    bodyweightKg: bodyweightKg,
    bodyweightMissing:
        bodyweightKg == null && bodyweightFactor > 0 && sets.isNotEmpty,
  );
}

/// Ohne Katalogwert: Körpergewichtsübungen und assistierte 100 %, sonst 0.
double _defaultBodyweightFactor(ExerciseKind kind) =>
    kind.hasRepetitions && kind != ExerciseKind.strength ? 1 : 0;

/// Katalog nach ID.
Map<String, CatalogExercise> catalogIndex(List<CatalogExercise> catalog) => {
  for (final exercise in catalog) exercise.id: exercise,
};

List<Workout> _finishedChronological(List<Workout> workouts) {
  final finished = workouts.where(isCountedWorkout).toList()
    ..sort((a, b) {
      final byStart = a.startedAtUtc.compareTo(b.startedAtUtc);
      return byStart == 0 ? a.workoutId.compareTo(b.workoutId) : byStart;
    });
  return finished;
}

/// Zählt für Kennzahlen, Rekorde und Zähler: beendet und nicht gelöscht.
bool isCountedWorkout(Workout workout) =>
    workout.endedAtUtc != null && workout.deletedAtUtc == null;

DateTime _parseCalendarDay(String value) {
  final parts = value.split('-');
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

double? _maxOrNull(Iterable<double> values) {
  double? max;
  for (final value in values) {
    if (max == null || value > max) max = value;
  }
  return max;
}
