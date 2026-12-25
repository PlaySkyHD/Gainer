import 'workout_input.dart';
import 'workout_model.dart';

/// Sätze auf Zeit oder Strecke (#1189): Kennzahlen, Vergleich und Texte. Der
/// Server rechnet gleich (`TimedSets.cs`, Fixture
/// `contracts/fixtures/training-statistics.json`).
class TimedSet {
  const TimedSet({
    required this.measure,
    this.loadKg,
    this.durationSeconds,
    this.distanceMeters,
  });

  /// Werte, die nicht zum Übungstyp gehören (Strecke eines Halts, Gewicht bei
  /// „auf Zeit“), zählen nicht.
  factory TimedSet.of(LoggedSet set, ExerciseKind kind, double weightFactor) {
    final weightKg = kind.hasWeight ? set.weightKg ?? 0 : 0.0;
    final duration = set.durationSeconds ?? 0;
    final distance = set.distanceMeters ?? 0;
    return TimedSet(
      measure: kind.measure,
      loadKg: weightKg > 0 ? weightKg * weightFactor : null,
      durationSeconds: duration >= 1 ? duration : null,
      distanceMeters: kind.measure == SetMeasure.carry && distance >= 1
          ? distance
          : null,
    );
  }

  final SetMeasure measure;

  /// Eingetragenes Gewicht × Gewichtsfaktor ohne Körpergewicht; null ohne oder
  /// mit 0 kg.
  final double? loadKg;
  final int? durationSeconds;
  final int? distanceMeters;
}

/// Bester Satz: höchstes Gewicht, dann weiteste Strecke, dann längste Dauer; bei
/// Gleichstand der erste. [compareLoad] vergleicht Gewichte ohne Rechenrest.
TimedSet? bestTimedSet(
  Iterable<TimedSet> sets,
  int Function(double a, double b) compareLoad,
) {
  TimedSet? best;
  for (final set in sets) {
    if (best == null || _compare(set, best, compareLoad) > 0) best = set;
  }
  return best;
}

int _compare(
  TimedSet a,
  TimedSet b,
  int Function(double a, double b) compareLoad,
) {
  final byLoad = compareLoad(a.loadKg ?? 0, b.loadKg ?? 0);
  if (byLoad != 0) return byLoad;
  final byDistance = (a.distanceMeters ?? 0).compareTo(b.distanceMeters ?? 0);
  if (byDistance != 0) return byDistance;
  return (a.durationSeconds ?? 0).compareTo(b.durationSeconds ?? 0);
}

/// „45 s“, ab einer Minute „1:30 min“.
String formatSetDuration(int seconds) => seconds < 60
    ? '$seconds s'
    : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} min';

/// Für VoiceOver: „45 Sekunden“, „1 Minute 30 Sekunden“.
String spokenSetDuration(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return [
    if (minutes > 0) '$minutes ${minutes == 1 ? 'Minute' : 'Minuten'}',
    if (rest > 0 || minutes == 0) '$rest ${rest == 1 ? 'Sekunde' : 'Sekunden'}',
  ].join(' ');
}

String formatSetDistance(int meters) => '$meters m';

/// Werte eines Satzes auf Zeit oder Strecke, wie sie in den Feldern stehen:
/// „45 s“, „+10 kg · 45 s“, „32 kg · 40 m“. Ohne Werte null; 0 kg Zusatzgewicht
/// steht nicht da.
String? timedSetText(LoggedSet set, ExerciseKind kind, WeightUnit unit) =>
    _joined(
      weight: _weightText(set.weightKg, kind, unit, unit.label),
      distance: _distanceOf(set, kind, formatSetDistance),
      duration: set.durationSeconds == null
          ? null
          : formatSetDuration(set.durationSeconds!),
    );

/// Wie [timedSetText] für VoiceOver.
String? spokenTimedSet(LoggedSet set, ExerciseKind kind, WeightUnit unit) =>
    _joined(
      weight: _weightText(
        set.weightKg,
        kind,
        unit,
        unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund',
      ),
      distance: _distanceOf(set, kind, (meters) => '$meters Meter'),
      duration: set.durationSeconds == null
          ? null
          : spokenSetDuration(set.durationSeconds!),
      separator: ', ',
    );

String? _joined({
  required String? weight,
  required String? distance,
  required String? duration,
  String separator = ' · ',
}) {
  final parts = [?weight, ?distance, ?duration];
  return parts.isEmpty ? null : parts.join(separator);
}

String? _distanceOf(
  LoggedSet set,
  ExerciseKind kind,
  String Function(int meters) format,
) {
  final meters = set.distanceMeters;
  return meters == null || kind.measure != SetMeasure.carry
      ? null
      : format(meters);
}

String? _weightText(
  double? weightKg,
  ExerciseKind kind,
  WeightUnit unit,
  String unitText,
) {
  if (weightKg == null || !kind.hasWeight) return null;
  if (kind == ExerciseKind.durationLoaded) {
    return weightKg == 0 ? null : '+${formatWeight(weightKg, unit)} $unitText';
  }
  return '${formatWeight(weightKg, unit)} $unitText';
}
