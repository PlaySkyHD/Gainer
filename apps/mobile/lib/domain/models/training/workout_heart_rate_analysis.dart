import 'workout_heart_rate.dart';
import 'workout_model.dart';

/// Warum ein erfasster Satz keine vollständigen Pulswerte hat.
enum SetHeartRateNote {
  /// Der nächste Satz folgte nach weniger als 60 s: keine Erholung.
  shortRest,

  /// Um den Satz gibt es weder Start- noch Spitzenwert.
  noData,
}

/// Pulswerte eines Satzes; die Erholung ist der Abfall in bpm (positiv, wenn
/// der Puls gefallen ist).
class SetHeartRate {
  const SetHeartRate({
    required this.setId,
    this.startBpm,
    this.peakBpm,
    this.recovery60Bpm,
    this.note,
  });

  final String setId;
  final int? startBpm;
  final int? peakBpm;
  final int? recovery60Bpm;
  final SetHeartRateNote? note;

  int? get riseBpm {
    final start = startBpm;
    final peak = peakBpm;
    return start == null || peak == null ? null : peak - start;
  }
}

/// Mittel der Satzwerte einer Übung, jedes über die Sätze mit diesem Wert.
class ExerciseHeartRate {
  const ExerciseHeartRate({
    required this.workoutExerciseId,
    this.averageStartBpm,
    this.averagePeakBpm,
    this.averageRiseBpm,
    this.averageRecovery60Bpm,
  });

  final String workoutExerciseId;
  final int? averageStartBpm;
  final int? averagePeakBpm;
  final int? averageRiseBpm;
  final int? averageRecovery60Bpm;

  /// Hat mindestens einen Wert.
  bool get hasValues =>
      averageStartBpm != null ||
      averagePeakBpm != null ||
      averageRiseBpm != null ||
      averageRecovery60Bpm != null;
}

/// Abgeleitete Pulswerte eines Krafttrainings, gleich gerechnet wie auf dem
/// Server (`contracts/fixtures/workout-heart-rate.json`). Für einen Satz mit
/// Satzzeit t: Spitze = Maximum in [t − 30 s, t + 15 s], Start = Minimum in
/// [max(t − 120 s, vorige Satzzeit + 15 s), t − 10 s], Anstieg = Spitze −
/// Start, Erholung = Spitze − Wert bei t + 60 s, außer der nächste Satz liegt
/// vor t + 60 s. Vorige und nächste Satzzeit gelten über alle Übungen; gleiche
/// Zeiten zählen nicht. Ein Fenster umfasst jedes berührte Intervall; Werte 0
/// zählen nicht. Mittel runden ab ,5 vom Nullpunkt weg.
class WorkoutHeartRateAnalysis {
  const WorkoutHeartRateAnalysis({
    required this.averageBpm,
    required this.maxBpm,
    required this.averageRecovery60Bpm,
    required this.sets,
    required this.exercises,
  });

  final int? averageBpm;
  final int? maxBpm;
  final int? averageRecovery60Bpm;

  /// Nur Sätze mit Satzzeit, in Übungs- und Satzreihenfolge.
  final List<SetHeartRate> sets;

  /// Je Übung des Trainings, in Reihenfolge.
  final List<ExerciseHeartRate> exercises;

  static const _peakBefore = Duration(seconds: 30);
  static const _peakAfter = Duration(seconds: 15);
  static const _startBefore = Duration(seconds: 120);
  static const _startEndBefore = Duration(seconds: 10);
  static const _startAfterPrevious = Duration(seconds: 15);
  static const _recovery = Duration(seconds: 60);

  /// null ohne gespeicherte Reihe.
  static WorkoutHeartRateAnalysis? of(Workout workout) {
    final heartRate = workout.heartRate;
    if (heartRate == null ||
        heartRate.heartRateBpm.isEmpty ||
        heartRate.sampleIntervalSeconds <= 0) {
      return null;
    }
    final series = _Series(workout.startedAtUtc.toUtc(), heartRate);
    final completions = _completions(workout);
    final sets = <SetHeartRate>[];
    final exercises = <ExerciseHeartRate>[];
    for (final block in workout.exercises) {
      final own = [
        for (final set in block.sets)
          if (set.completedAtUtc case final at?)
            _forSet(series, set.setId, at.toUtc(), completions),
      ];
      sets.addAll(own);
      exercises.add(_forExercise(block.workoutExerciseId, own));
    }
    final signal = [
      for (final value in heartRate.heartRateBpm)
        if (value > 0) value,
    ];
    return WorkoutHeartRateAnalysis(
      averageBpm: roundedMean(signal),
      maxBpm: _max(signal),
      averageRecovery60Bpm: roundedMean(sets.map((item) => item.recovery60Bpm)),
      sets: List.unmodifiable(sets),
      exercises: List.unmodifiable(exercises),
    );
  }

  /// Alle Satzzeiten des Trainings, aufsteigend und ohne Doppel.
  static List<DateTime> _completions(Workout workout) => {
    for (final block in workout.exercises)
      for (final set in block.sets)
        if (set.completedAtUtc case final at?) at.toUtc(),
  }.toList()..sort();

  static ExerciseHeartRate _forExercise(
    String workoutExerciseId,
    List<SetHeartRate> sets,
  ) => ExerciseHeartRate(
    workoutExerciseId: workoutExerciseId,
    averageStartBpm: roundedMean(sets.map((item) => item.startBpm)),
    averagePeakBpm: roundedMean(sets.map((item) => item.peakBpm)),
    averageRiseBpm: roundedMean(sets.map((item) => item.riseBpm)),
    averageRecovery60Bpm: roundedMean(sets.map((item) => item.recovery60Bpm)),
  );

  SetHeartRate? forSet(String setId) {
    for (final set in sets) {
      if (set.setId == setId) return set;
    }
    return null;
  }

  ExerciseHeartRate? forExercise(String workoutExerciseId) {
    for (final exercise in exercises) {
      if (exercise.workoutExerciseId == workoutExerciseId) return exercise;
    }
    return null;
  }

  static SetHeartRate _forSet(
    _Series series,
    String setId,
    DateTime completedAt,
    List<DateTime> completions,
  ) {
    final peak = _max(
      series.window(
        completedAt.subtract(_peakBefore),
        completedAt.add(_peakAfter),
      ),
    );
    var startFrom = completedAt.subtract(_startBefore);
    final previous = _previous(completions, completedAt);
    if (previous != null &&
        previous.add(_startAfterPrevious).isAfter(startFrom)) {
      startFrom = previous.add(_startAfterPrevious);
    }
    final start = _min(
      series.window(startFrom, completedAt.subtract(_startEndBefore)),
    );
    final next = _next(completions, completedAt);
    final shortRest = next != null && next.isBefore(completedAt.add(_recovery));
    final after = series.at(completedAt.add(_recovery));
    final recovery = shortRest || peak == null || after == null
        ? null
        : peak - after;
    SetHeartRateNote? note;
    if (start == null && peak == null) {
      note = SetHeartRateNote.noData;
    } else if (shortRest) {
      note = SetHeartRateNote.shortRest;
    }
    return SetHeartRate(
      setId: setId,
      startBpm: start,
      peakBpm: peak,
      recovery60Bpm: recovery,
      note: note,
    );
  }

  static DateTime? _previous(List<DateTime> completions, DateTime at) {
    DateTime? previous;
    for (final time in completions) {
      if (!time.isBefore(at)) break;
      previous = time;
    }
    return previous;
  }

  static DateTime? _next(List<DateTime> completions, DateTime at) {
    for (final time in completions) {
      if (time.isAfter(at)) return time;
    }
    return null;
  }

  static int? _max(Iterable<int> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);

  static int? _min(Iterable<int> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a < b ? a : b);
}

/// Mittel der vorhandenen Werte auf ganze bpm, ab ,5 vom Nullpunkt weg
/// (−1,5 → −2), in ganzen Zahlen gerechnet wie `decimal` auf dem Server;
/// null ohne Werte.
int? roundedMean(Iterable<int?> values) {
  var sum = 0;
  var count = 0;
  for (final value in values) {
    if (value == null) continue;
    sum += value;
    count++;
  }
  if (count == 0) return null;
  final quotient = sum ~/ count;
  final remainder = sum.remainder(count).abs();
  if (2 * remainder < count) return quotient;
  return sum.isNegative ? quotient - 1 : quotient + 1;
}

/// Pulsreihe mit Intervallindex ab Trainingsstart.
class _Series {
  _Series(this.startedAtUtc, WorkoutHeartRate heartRate)
    : values = heartRate.heartRateBpm,
      intervalMicroseconds =
          heartRate.sampleIntervalSeconds * Duration.microsecondsPerSecond;

  final DateTime startedAtUtc;
  final List<int> values;
  final int intervalMicroseconds;

  /// Werte über 0 jedes Intervalls, das [from, to] berührt; leer, wenn from
  /// nach to liegt.
  Iterable<int> window(DateTime from, DateTime to) sync* {
    if (from.isAfter(to)) return;
    final first = _index(from) < 0 ? 0 : _index(from);
    final last = _index(to) > values.length - 1
        ? values.length - 1
        : _index(to);
    for (var index = first; index <= last; index++) {
      if (values[index] > 0) yield values[index];
    }
  }

  /// Wert des Intervalls von [at]; null außerhalb der Reihe oder ohne Signal.
  int? at(DateTime at) {
    final index = _index(at);
    if (index < 0 || index >= values.length || values[index] <= 0) return null;
    return values[index];
  }

  /// Intervallindex, auch vor dem Start abgerundet. `%` ist in Dart nie
  /// negativ, die Differenz also ein Vielfaches des Intervalls.
  int _index(DateTime at) {
    final offset = at.difference(startedAtUtc).inMicroseconds;
    return (offset - offset % intervalMicroseconds) ~/ intervalMicroseconds;
  }
}
