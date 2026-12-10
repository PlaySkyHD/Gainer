import '../body/body_tracking.dart';
import 'exercise_alternatives.dart';
import 'exercise_catalog_model.dart';
import 'muscle_volume.dart' show MuscleRole;
import 'muscles.dart';
import 'training_schedule.dart';
import 'training_statistics.dart';
import 'training_trends.dart';
import 'workout_model.dart';

/// Entwicklung einer Übung im Zeitraum, gemessen am geschätzten 1RM.
enum ExerciseProgressStatus {
  progressing,
  stagnating,
  regressing,
  insufficientData,
}

enum FatigueSignalKind {
  /// Die Wiederholungen der Topsätze fielen zweimal in Folge bei gleichem
  /// oder geringerem Gewicht.
  decliningRepetitions,

  /// In den letzten zwei Einheiten hatte mehr als die Hälfte der Sätze mit
  /// RIR den Wert 0.
  failureOnMostSets,

  /// Die letzte Einheit verlor mindestens 20 % Volumen und 5 % 1RM gegenüber
  /// den Einheiten davor.
  volumeAndStrengthDrop,
}

enum RecommendationKind {
  increaseWeight,
  increaseReps,
  keepWeight,
  deload,
  changeStimulus,
}

enum AnalysisCauseKind {
  /// Wochensätze eines Muskels der Übung fielen von der ersten zur zweiten
  /// Zeitraumhälfte um mindestens 20 %.
  muscleVolumeDecreased,

  /// Wochensätze eines Muskels der Übung stiegen um mindestens 20 %.
  muscleVolumeIncreased,

  /// Eine andere Übung mit demselben Hauptmuskel hat ein Ermüdungssignal.
  sharedMuscleFatigue,

  /// Die Gesamtanalyse ist ermüdet.
  overallFatigue,
}

/// Möglicher Grund für eine stagnierende oder sinkende Übung; nicht zur Art
/// passende Felder sind `null`. Hilfsmuskeln zählen halb wie in der
/// Muskelkarte.
class AnalysisCause {
  const AnalysisCause({
    required this.kind,
    this.muscle,
    this.role,
    this.firstHalfSetsPerWeek,
    this.secondHalfSetsPerWeek,
    this.changePercent,
    this.otherExerciseId,
    this.otherExerciseName,
    this.exercisesWithFatigue,
    this.eligibleExercises,
  });

  final AnalysisCauseKind kind;
  final Muscle? muscle;
  final MuscleRole? role;
  final double? firstHalfSetsPerWeek;
  final double? secondHalfSetsPerWeek;
  final double? changePercent;
  final String? otherExerciseId;
  final String? otherExerciseName;
  final int? exercisesWithFatigue;
  final int? eligibleExercises;
}

/// Zeitraum der Trainingsanalyse; ohne „Alle“, weil die Analyse begrenzt ist.
const analysisPeriods = [
  TrendPeriod.fourWeeks,
  TrendPeriod.threeMonths,
  TrendPeriod.year,
];

const _minimumSessions = 3;
const _sessionsForChangeStimulus = 4;
const _defaultStepCents = 250;
const _minimumStepCents = 100;
const _trendThresholdPercent = 2.5;

/// Ein Training einer Übung mit ihren Arbeitssätzen (ohne Aufwärmsätze).
class AnalysisSession {
  const AnalysisSession({
    required this.workoutId,
    required this.day,
    required this.workingSets,
    required this.volumeKg,
    required this.estimatedOneRepMaxKg,
    required this.topWeightKg,
    required this.topSetMinRepetitions,
    required this.topSetMaxRepetitions,
    required this.topLoggedWeightKg,
    required this.ratedSets,
    required this.zeroRirSets,
    required this.bodyweightMissing,
  });

  final String workoutId;
  final LocalDay day;
  final int workingSets;
  final double volumeKg;
  final double estimatedOneRepMaxKg;

  /// Höchstes effektives Gewicht; Topsätze sind die Sätze mit diesem Gewicht.
  final double topWeightKg;
  final int topSetMinRepetitions;
  final int topSetMaxRepetitions;

  /// Größtes eingetragenes Gewicht der Topsätze (Zusatz- oder Unterstützungsgewicht).
  final double? topLoggedWeightKg;
  final int ratedSets;
  final int zeroRirSets;

  /// Körpergewichtsanteil ohne Check-in am oder vor dem Tag: das effektive
  /// Gewicht ist unvollständig, die Einheit zählt nicht für Trends, Status
  /// und Ermüdung.
  final bool bodyweightMissing;
}

/// Ermüdungssignal mit Belegen; nicht zur Art passende Felder sind `null`.
class FatigueSignal {
  const FatigueSignal({
    required this.kind,
    required this.sessions,
    this.fromRepetitions,
    this.toRepetitions,
    this.weightKg,
    this.zeroRirSets,
    this.ratedSets,
    this.volumeChangePercent,
    this.estimatedOneRepMaxChangePercent,
  });

  final FatigueSignalKind kind;
  final int sessions;
  final int? fromRepetitions;
  final int? toRepetitions;
  final double? weightKg;
  final int? zeroRirSets;
  final int? ratedSets;
  final double? volumeChangePercent;
  final double? estimatedOneRepMaxChangePercent;
}

/// Regelbasierter Vorschlag für das nächste Training.
class TrainingRecommendation {
  const TrainingRecommendation({
    required this.kind,
    this.suggestedWeightKg,
    this.suggestedRepetitions,
    this.repetitionRangeLow,
    this.repetitionRangeHigh,
    this.weightStepKg,
    this.sessionsSinceBest = 0,
    this.weightChangePercent,
    this.sleepMinutes,
    this.alternatives = const [],
  });

  final RecommendationKind kind;
  final double? suggestedWeightKg;
  final int? suggestedRepetitions;
  final int? repetitionRangeLow;
  final int? repetitionRangeHigh;
  final double? weightStepKg;
  final int sessionsSinceBest;

  /// Änderung des Gewichts beim Deload in Prozent (auf zwei Stellen gerundet).
  final double? weightChangePercent;

  /// Schlafdauer der letzten Nacht, wenn die Schlafbremse aus „Gewicht
  /// erhöhen“ „Gewicht halten“ gemacht hat; sonst `null`.
  final int? sleepMinutes;

  /// Bei „Reiz wechseln“ bis zu drei Alternativen nach Muskelüberschneidung
  /// ([rankExerciseAlternatives]); sonst oder ohne Katalogeintrag leer.
  final List<ExerciseAlternative> alternatives;

  TrainingRecommendation _withAlternatives(List<ExerciseAlternative> value) =>
      TrainingRecommendation(
        kind: kind,
        suggestedWeightKg: suggestedWeightKg,
        suggestedRepetitions: suggestedRepetitions,
        repetitionRangeLow: repetitionRangeLow,
        repetitionRangeHigh: repetitionRangeHigh,
        weightStepKg: weightStepKg,
        sessionsSinceBest: sessionsSinceBest,
        weightChangePercent: weightChangePercent,
        sleepMinutes: sleepMinutes,
        alternatives: value,
      );

  /// „Gewicht halten“ mit dem letzten Topsatz [last] nach einer kurzen Nacht.
  TrainingRecommendation _keptAfterShortSleep(
    AnalysisSession last,
    int minutes,
  ) => TrainingRecommendation(
    kind: RecommendationKind.keepWeight,
    suggestedWeightKg: last.topLoggedWeightKg,
    suggestedRepetitions: last.topSetMinRepetitions,
    repetitionRangeLow: repetitionRangeLow,
    repetitionRangeHigh: repetitionRangeHigh,
    weightStepKg: weightStepKg,
    sessionsSinceBest: sessionsSinceBest,
    weightChangePercent: weightChangePercent,
    sleepMinutes: minutes,
    alternatives: alternatives,
  );

  /// Begründung auf Deutsch, gleich formuliert wie auf dem Server.
  /// [formatWeight] formatiert Gewichte, Standard „92,5 kg“.
  String text({String Function(double kg)? formatWeight}) {
    final format = formatWeight ?? (kg) => '${formatAnalysisNumber(kg)} kg';
    final range = '$repetitionRangeLow–$repetitionRangeHigh Wdh.';
    final weight = switch (suggestedWeightKg) {
      final kg? => format(kg),
      null => null,
    };
    final reps = suggestedRepetitions;
    return switch (kind) {
      RecommendationKind.increaseWeight =>
        'Oberes Ende von $range in allen Sätzen erreicht: nächstes Mal '
            '$weight mit $reps Wdh.',
      RecommendationKind.increaseReps =>
        weight == null
            ? 'Im Bereich $range: auf $reps Wdh. je Satz steigern.'
            : 'Im Bereich $range: $weight halten und auf $reps Wdh. je Satz '
                  'steigern.',
      RecommendationKind.keepWeight when sleepMinutes != null =>
        'Gewicht halten: letzte Nacht ${formatSleepDuration(sleepMinutes!)} '
            'Schlaf (6 h oder weniger).',
      RecommendationKind.keepWeight =>
        'Unter $repetitionRangeLow Wdh. im Bereich $range: '
            '${weight ?? 'Belastung'} halten, bis alle Sätze $reps Wdh. '
            'schaffen.',
      RecommendationKind.deload =>
        weight == null
            ? 'Ermüdung oder Leistungsabfall: nächstes Mal leichter trainieren '
                  'oder einen Ruhetag mehr einplanen.'
            : 'Ermüdung oder Leistungsabfall: nächstes Mal $weight '
                  '(${formatSigned(weightChangePercent ?? 0, suffix: ' %')}) '
                  'und nicht bis zum Muskelversagen.',
      RecommendationKind.changeStimulus =>
        repetitionRangeHigh == null
            ? 'Seit $sessionsSinceBest Trainings kein neuer Bestwert: '
                  'Wiederholungsbereich oder Übungsvariante wechseln.'
            : 'Oberes Ende von $range erreicht: schwerere Variante wählen '
                  'oder Unterstützung verringern.',
    };
  }
}

class ExerciseAnalysis {
  const ExerciseAnalysis({
    required this.exerciseId,
    required this.name,
    required this.exerciseType,
    required this.sessions,
    required this.bestEstimatedOneRepMaxKg,
    required this.sessionsSinceBest,
    required this.estimatedOneRepMaxFirstKg,
    required this.estimatedOneRepMaxLastKg,
    required this.estimatedOneRepMaxChangePercent,
    required this.topWeightChangePercent,
    required this.topRepetitionsChange,
    required this.volumeChangePercent,
    required this.volumePerWeekKg,
    required this.workingSetsPerWeek,
    required this.status,
    required this.fatigueSignals,
    required this.recommendation,
    this.causes = const [],
  });

  final String exerciseId;
  final String name;
  final ExerciseKind exerciseType;

  /// Alle Einheiten im Zeitraum, mindestens eine.
  final List<AnalysisSession> sessions;
  final double? bestEstimatedOneRepMaxKg;
  final int sessionsSinceBest;

  /// Mittel des 1RM im ersten bzw. letzten Drittel der Einheiten.
  final double? estimatedOneRepMaxFirstKg;
  final double? estimatedOneRepMaxLastKg;
  final double? estimatedOneRepMaxChangePercent;
  final double? topWeightChangePercent;
  final double? topRepetitionsChange;
  final double? volumeChangePercent;
  final double volumePerWeekKg;
  final double workingSetsPerWeek;
  final ExerciseProgressStatus status;
  final List<FatigueSignal> fatigueSignals;
  final TrainingRecommendation recommendation;

  /// Mögliche Gründe bei Stagnation oder Rückschritt ([analysisCausesOf]);
  /// sonst leer.
  final List<AnalysisCause> causes;

  ExerciseAnalysis _linked(
    List<AnalysisCause> causes,
    TrainingRecommendation recommendation,
  ) => ExerciseAnalysis(
    exerciseId: exerciseId,
    name: name,
    exerciseType: exerciseType,
    sessions: sessions,
    bestEstimatedOneRepMaxKg: bestEstimatedOneRepMaxKg,
    sessionsSinceBest: sessionsSinceBest,
    estimatedOneRepMaxFirstKg: estimatedOneRepMaxFirstKg,
    estimatedOneRepMaxLastKg: estimatedOneRepMaxLastKg,
    estimatedOneRepMaxChangePercent: estimatedOneRepMaxChangePercent,
    topWeightChangePercent: topWeightChangePercent,
    topRepetitionsChange: topRepetitionsChange,
    volumeChangePercent: volumeChangePercent,
    volumePerWeekKg: volumePerWeekKg,
    workingSetsPerWeek: workingSetsPerWeek,
    status: status,
    fatigueSignals: fatigueSignals,
    recommendation: recommendation,
    causes: causes,
  );

  /// Einheiten mit vollständigem effektivem Gewicht; nur sie zählen für
  /// Trends, Status und Ermüdung.
  int get trendSessions =>
      sessions.where((item) => !item.bodyweightMissing).length;
}

/// Volumen und Arbeitssätze aller Übungen in 7 Tagen ab dem Zeitraumbeginn.
class AnalysisWeek {
  const AnalysisWeek({
    required this.start,
    required this.complete,
    required this.volumeKg,
    required this.workingSets,
  });

  final LocalDay start;

  /// Der Abschnitt endet spätestens heute.
  final bool complete;
  final double volumeKg;
  final int workingSets;
}

class TrainingAnalysisOverall {
  const TrainingAnalysisOverall({
    required this.weeks,
    required this.weeklyVolumeChangePercent,
    required this.exercisesWithFatigue,
    required this.eligibleExercises,
    required this.fatigued,
  });

  final List<AnalysisWeek> weeks;
  final double? weeklyVolumeChangePercent;

  /// Übungen mit mindestens drei Trend-Einheiten und einem Signal.
  final int exercisesWithFatigue;
  final int eligibleExercises;
  final bool fatigued;
}

/// Trainingsanalyse eines Zeitraums. Die Regeln stehen in
/// `contracts/fixtures/training-analysis.json`; der Server rechnet sie gleich
/// (`get_training_analysis`). Prozentwerte werden vor jedem Vergleich mit
/// einer Schwelle auf zwei Stellen gerundet, damit `double` und `decimal`
/// gleich entscheiden.
/// Version der Regeln der Trainingsanalyse; der Server meldet dieselbe.
/// v2: Deload auf die Stufe abgerundet und Schlafbremse; v1 war das
/// unversionierte Verhalten.
const trainingAnalysisAlgorithmVersion = 'training-analysis-v2';

/// Höchstens so viele Minuten Schlaf im Check-in des Analysetags bremsen eine
/// Gewichtssteigerung (konservative Gainer-Heuristik).
const shortNightSleepMinutes = 360;

/// „5 h 40 min“, volle Stunden „6 h“, unter einer Stunde „45 min“.
String formatSleepDuration(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest min';
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}

class TrainingAnalysis {
  const TrainingAnalysis({
    required this.period,
    required this.start,
    required this.today,
    required this.exercises,
    required this.overall,
  });

  final TrendPeriod period;
  final LocalDay start;
  final LocalDay today;
  final List<ExerciseAnalysis> exercises;
  final TrainingAnalysisOverall overall;

  /// Version der Regeln ([trainingAnalysisAlgorithmVersion]).
  String get algorithmVersion => trainingAnalysisAlgorithmVersion;

  bool get isEmpty => exercises.isEmpty;

  static TrainingAnalysis compute(
    List<Workout> workouts, {
    required List<DailyCheckIn> checkIns,
    required List<CatalogExercise> catalog,
    required TrendPeriod period,
    required LocalDay today,
    LocalDay Function(DateTime utc) dayOf = localDayOfUtc,

    /// Index von [catalog], wenn der Aufrufer ihn schon gebaut hat.
    ExerciseCatalogIndex? index,
  }) {
    final start = TrainingTrends.fixedStart(period, today);
    if (start == null) {
      throw ArgumentError.value(
        period,
        'period',
        'Zeitraum muss begrenzt sein.',
      );
    }
    // Nur die Trainings des Zeitraums sortieren, nicht die ganze Historie.
    final inPeriod = <(Workout, LocalDay)>[
      for (final workout in workouts)
        if (isCountedWorkout(workout))
          if (dayOf(workout.startedAtUtc) case final day
              when !day.isBefore(start) && !day.isAfter(today))
            (workout, day),
    ]..sort(_chronological);
    final catalogById = catalogIndex(catalog);
    final collectors = <String, _ExerciseCollector>{};
    for (final (workout, day) in inPeriod) {
      final stats = blockStatsOf(
        workout,
        bodyweightKg: bodyweightForWorkout(
          workout,
          checkIns,
          localDayOf: (utc) => dayOf(utc).toIso(),
        ),
        catalogById: catalogById,
      );
      _collect(workout, day, stats, collectors);
    }
    final days = start.daysUntil(today) + 1;
    final analyses = [
      for (final collector in collectors.values)
        if (collector.hasSessions) collector.analyze(days),
    ]..sort(_byLastSession);
    final overall = _overall(analyses, start, today);
    return TrainingAnalysis(
      period: period,
      start: start,
      today: today,
      exercises: _link(
        analyses,
        overall,
        index ?? ExerciseCatalogIndex.of(catalog),
        (start: start, today: today),
        _sleepOn(checkIns, today),
      ),
      overall: overall,
    );
  }

  /// Schlaf aus dem Check-in von [today]; ohne Check-in oder Wert `null`.
  static int? _sleepOn(List<DailyCheckIn> checkIns, LocalDay today) {
    final iso = today.toIso();
    for (final checkIn in checkIns) {
      if (checkIn.localDate == iso) return checkIn.sleepMinutes;
    }
    return null;
  }

  /// Ergänzt Gründe, bei „Reiz wechseln“ Alternativen aus dem Katalog und
  /// wendet die Schlafbremse an.
  static List<ExerciseAnalysis> _link(
    List<ExerciseAnalysis> analyses,
    TrainingAnalysisOverall overall,
    ExerciseCatalogIndex catalog,
    ({LocalDay start, LocalDay today}) period,
    int? sleepMinutes,
  ) {
    final halves = AnalysisHalves.of(
      analyses,
      catalog.muscles,
      period.start,
      period.today,
    );
    return [
      for (final item in analyses)
        item._linked(
          analysisCausesOf(item, analyses, overall, catalog.muscles, halves),
          _withSleepBrake(
            item,
            _withAlternatives(item, catalog.find(item.exerciseId), catalog),
            sleepMinutes,
          ),
        ),
    ];
  }

  /// Schlafbremse: Nach höchstens [shortNightSleepMinutes] Minuten Schlaf
  /// wird aus „Gewicht erhöhen“ „Gewicht halten“ mit Gewicht und
  /// Wiederholungen des letzten Topsatzes. Ohne Schlafwert keine Bremse:
  /// fehlend ist nicht 0.
  static TrainingRecommendation _withSleepBrake(
    ExerciseAnalysis item,
    TrainingRecommendation recommendation,
    int? sleepMinutes,
  ) {
    if (sleepMinutes == null ||
        sleepMinutes > shortNightSleepMinutes ||
        recommendation.kind != RecommendationKind.increaseWeight) {
      return recommendation;
    }
    return recommendation._keptAfterShortSleep(
      item.sessions.last,
      sleepMinutes,
    );
  }

  static TrainingRecommendation _withAlternatives(
    ExerciseAnalysis item,
    CatalogExercise? target,
    ExerciseCatalogIndex catalog,
  ) {
    final recommendation = item.recommendation;
    if (target == null ||
        recommendation.kind != RecommendationKind.changeStimulus) {
      return recommendation;
    }
    return recommendation._withAlternatives(
      rankExerciseAlternatives(
        target,
        catalog,
        limit: alternativesForRecommendation,
      ),
    );
  }

  static int _chronological((Workout, LocalDay) a, (Workout, LocalDay) b) {
    final byStart = a.$1.startedAtUtc.compareTo(b.$1.startedAtUtc);
    return byStart == 0 ? a.$1.workoutId.compareTo(b.$1.workoutId) : byStart;
  }

  static void _collect(
    Workout workout,
    LocalDay day,
    List<ExerciseStats> stats,
    Map<String, _ExerciseCollector> collectors,
  ) {
    final inWorkout = <_ExerciseCollector>[];
    for (var i = 0; i < workout.exercises.length; i++) {
      final block = workout.exercises[i];
      final collector = collectors.putIfAbsent(
        block.sourceExerciseId,
        () => _ExerciseCollector(block.sourceExerciseId),
      );
      collector.addBlock(block, stats[i]);
      if (!inWorkout.contains(collector)) inWorkout.add(collector);
    }
    for (final collector in inWorkout) {
      collector.endWorkout(workout.workoutId, day);
    }
  }

  static int _byLastSession(ExerciseAnalysis a, ExerciseAnalysis b) {
    final byDay = b.sessions.last.day.compareTo(a.sessions.last.day);
    if (byDay != 0) return byDay;
    final byName = a.name.compareTo(b.name);
    return byName != 0 ? byName : a.exerciseId.compareTo(b.exerciseId);
  }

  static TrainingAnalysisOverall _overall(
    List<ExerciseAnalysis> analyses,
    LocalDay start,
    LocalDay today,
  ) {
    final days = start.daysUntil(today) + 1;
    final count = (days + 6) ~/ 7;
    final volume = List<double>.filled(count, 0);
    final sets = List<int>.filled(count, 0);
    for (final analysis in analyses) {
      for (final session in analysis.sessions) {
        final index = start.daysUntil(session.day) ~/ 7;
        volume[index] += session.volumeKg;
        sets[index] += session.workingSets;
      }
    }
    final weeks = [
      for (var i = 0; i < count; i++)
        AnalysisWeek(
          start: start.addDays(7 * i),
          complete: !start.addDays(7 * i + 6).isAfter(today),
          volumeKg: volume[i],
          workingSets: sets[i],
        ),
    ];
    final thirds = _Thirds.of([
      for (final week in weeks)
        if (week.complete) week.volumeKg,
    ]);
    final eligible = [
      for (final item in analyses)
        if (item.trendSessions >= _minimumSessions) item,
    ];
    final fatigued = eligible
        .where((item) => item.fatigueSignals.isNotEmpty)
        .length;
    return TrainingAnalysisOverall(
      weeks: weeks,
      weeklyVolumeChangePercent: _percent(thirds.first, thirds.last),
      exercisesWithFatigue: fatigued,
      eligibleExercises: eligible.length,
      fatigued:
          eligible.isNotEmpty &&
          fatigued > 0 &&
          fatigued * 3 >= eligible.length,
    );
  }
}

/// Bis zu zwei Nachkommastellen mit Komma und Tausenderpunkt, z. B. „1.002,5“.
String formatAnalysisNumber(double value) {
  var text = value.toStringAsFixed(2);
  text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  final negative = text.startsWith('-');
  if (negative) text = text.substring(1);
  final parts = text.split('.');
  final digits = parts.first;
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write('.');
    grouped.write(digits[i]);
  }
  final fraction = parts.length > 1 ? ',${parts[1]}' : '';
  return '${negative ? '-' : ''}$grouped$fraction';
}

/// Zahl mit Vorzeichen und typografischem Minus, z. B. „−9,26 %“ oder „+3“.
/// [format] formatiert den Betrag, Standard [formatAnalysisNumber].
String formatSigned(
  double value, {
  String suffix = '',
  String Function(double value) format = formatAnalysisNumber,
}) {
  final text = format(value.abs());
  var sign = '';
  if (text != '0') sign = value < 0 ? '−' : '+';
  if (value == 0) sign = '';
  return '$sign$text$suffix';
}

int _cents(double value) => (value * 100).round();

/// Änderung in Prozent, vor jedem Vergleich auf zwei Stellen gerundet.
double? _percent(double? from, double? to) {
  if (from == null || to == null || from == 0) return null;
  return roundToTwoDecimals((to - from) / from * 100);
}

double? _maxOrNull(Iterable<double?> values) {
  double? max;
  for (final value in values) {
    if (value != null && (max == null || value > max)) max = value;
  }
  return max;
}

class _WorkingSet {
  const _WorkingSet(this.result);

  final SetResult result;

  double get effectiveWeightKg => result.effectiveWeightKg;
  int get repetitions => result.repetitions;
  double? get loggedWeightKg => result.set.weightKg;
  double? get rir => result.set.rir;
}

/// Mittel des ersten und letzten Drittels (mindestens je ein Wert); `null`
/// unter zwei Werten.
class _Thirds {
  const _Thirds(this.first, this.last);

  factory _Thirds.of(List<double> values) {
    if (values.length < 2) return const _Thirds(null, null);
    final size = values.length ~/ 3 < 1 ? 1 : values.length ~/ 3;
    double mean(Iterable<double> part) =>
        part.fold<double>(0, (sum, value) => sum + value) / size;
    return _Thirds(
      mean(values.take(size)),
      mean(values.skip(values.length - size)),
    );
  }

  final double? first;
  final double? last;
}

class _ExerciseCollector {
  _ExerciseCollector(this.exerciseId);

  final String exerciseId;
  final List<AnalysisSession> _sessions = [];
  final Set<int> _loggedCents = {};
  final List<_WorkingSet> _current = [];
  var _currentBodyweightMissing = false;
  String _name = '';
  ExerciseKind _type = ExerciseKind.strength;

  bool get hasSessions => _sessions.isNotEmpty;

  void addBlock(WorkoutBlock block, ExerciseStats stats) {
    _name = block.exerciseNameSnapshot;
    _type = block.exerciseTypeSnapshot;
    if (stats.bodyweightMissing) _currentBodyweightMissing = true;
    for (final result in stats.sets) {
      _current.add(_WorkingSet(result));
      if (result.set.weightKg case final logged?) {
        _loggedCents.add(_cents(logged));
      }
    }
  }

  void endWorkout(String workoutId, LocalDay day) {
    if (_current.isEmpty) return;
    final topCents = _current
        .map((set) => _cents(set.effectiveWeightKg))
        .reduce((a, b) => a > b ? a : b);
    final top = [
      for (final set in _current)
        if (_cents(set.effectiveWeightKg) == topCents) set,
    ];
    final topReps = [for (final set in top) set.repetitions];
    _sessions.add(
      AnalysisSession(
        workoutId: workoutId,
        day: day,
        workingSets: _current.length,
        volumeKg: _current.fold<double>(
          0,
          (sum, set) => sum + set.result.volumeKg,
        ),
        estimatedOneRepMaxKg: _maxOrNull(
          _current.map((set) => set.result.estimatedOneRepMaxKg),
        )!,
        topWeightKg: _maxOrNull(_current.map((set) => set.effectiveWeightKg))!,
        topSetMinRepetitions: topReps.reduce((a, b) => a < b ? a : b),
        topSetMaxRepetitions: topReps.reduce((a, b) => a > b ? a : b),
        topLoggedWeightKg: _maxOrNull(top.map((set) => set.loggedWeightKg)),
        ratedSets: _current.where((set) => set.rir != null).length,
        zeroRirSets: _current.where((set) => (set.rir ?? 1) <= 0).length,
        bodyweightMissing: _currentBodyweightMissing,
      ),
    );
    _current.clear();
    _currentBodyweightMissing = false;
  }

  ExerciseAnalysis analyze(int days) {
    final weeks = days / 7;
    final trend = [
      for (final item in _sessions)
        if (!item.bodyweightMissing) item,
    ];
    final e1rm = _Thirds.of([
      for (final item in trend) item.estimatedOneRepMaxKg,
    ]);
    final topWeight = _Thirds.of([for (final item in trend) item.topWeightKg]);
    final reps = _Thirds.of([
      for (final item in trend) item.topSetMaxRepetitions.toDouble(),
    ]);
    final volume = _Thirds.of([for (final item in trend) item.volumeKg]);
    final sinceBest = _sessionsSinceBest(trend);
    final e1rmChange = _percent(e1rm.first, e1rm.last);
    final status = _statusOf(trend.length, e1rmChange, sinceBest);
    final fatigue = _fatigueSignals(trend);
    final firstReps = reps.first;
    final lastReps = reps.last;
    return ExerciseAnalysis(
      exerciseId: exerciseId,
      name: _name,
      exerciseType: _type,
      sessions: List.unmodifiable(_sessions),
      bestEstimatedOneRepMaxKg: _maxOrNull(
        trend.map((item) => item.estimatedOneRepMaxKg),
      ),
      sessionsSinceBest: sinceBest,
      estimatedOneRepMaxFirstKg: e1rm.first,
      estimatedOneRepMaxLastKg: e1rm.last,
      estimatedOneRepMaxChangePercent: e1rmChange,
      topWeightChangePercent: _percent(topWeight.first, topWeight.last),
      topRepetitionsChange: firstReps != null && lastReps != null
          ? lastReps - firstReps
          : null,
      volumeChangePercent: _percent(volume.first, volume.last),
      volumePerWeekKg:
          _sessions.fold<double>(0, (sum, item) => sum + item.volumeKg) / weeks,
      workingSetsPerWeek:
          _sessions.fold<int>(0, (sum, item) => sum + item.workingSets) / weeks,
      status: status,
      fatigueSignals: fatigue,
      recommendation: _recommendation(
        _sessions.last,
        type: _type,
        status: status,
        fatigued: fatigue.isNotEmpty,
        sinceBest: sinceBest,
        stepCents: _stepCents(),
      ),
    );
  }

  /// Einheiten nach der ersten mit dem höchsten 1RM.
  static int _sessionsSinceBest(List<AnalysisSession> trend) {
    if (trend.isEmpty) return 0;
    final best = _maxOrNull(trend.map((item) => item.estimatedOneRepMaxKg));
    final index = trend.indexWhere((item) => item.estimatedOneRepMaxKg == best);
    return trend.length - 1 - index;
  }

  /// Kleinster Abstand von mindestens 1 kg zwischen eingetragenen Gewichten
  /// (kleinere sind Tippfehler), höchstens 2,5 kg; ohne Abstand 2,5 kg.
  int _stepCents() {
    final sorted = _loggedCents.toList()..sort();
    var step = _defaultStepCents;
    for (final weight in sorted) {
      for (final other in sorted) {
        final gap = other - weight;
        if (gap >= _minimumStepCents) {
          if (gap < step) step = gap;
          break;
        }
      }
    }
    return step;
  }
}

ExerciseProgressStatus _statusOf(int count, double? change, int sinceBest) {
  if (count < _minimumSessions || change == null) {
    return ExerciseProgressStatus.insufficientData;
  }
  if (change <= -_trendThresholdPercent) {
    return ExerciseProgressStatus.regressing;
  }
  return change >= _trendThresholdPercent && sinceBest < _minimumSessions
      ? ExerciseProgressStatus.progressing
      : ExerciseProgressStatus.stagnating;
}

List<FatigueSignal> _fatigueSignals(List<AnalysisSession> sessions) => [
  ?_decliningRepetitions(sessions),
  ?_failureOnMostSets(sessions),
  ?_volumeAndStrengthDrop(sessions),
];

FatigueSignal? _decliningRepetitions(List<AnalysisSession> sessions) {
  if (sessions.length < _minimumSessions) return null;
  final first = sessions[sessions.length - 3];
  final second = sessions[sessions.length - 2];
  final last = sessions.last;
  final sameOrLower =
      _cents(second.topWeightKg) <= _cents(first.topWeightKg) &&
      _cents(last.topWeightKg) <= _cents(second.topWeightKg);
  final falling =
      second.topSetMaxRepetitions < first.topSetMaxRepetitions &&
      last.topSetMaxRepetitions < second.topSetMaxRepetitions;
  if (!sameOrLower || !falling) return null;
  return FatigueSignal(
    kind: FatigueSignalKind.decliningRepetitions,
    sessions: _minimumSessions,
    fromRepetitions: first.topSetMaxRepetitions,
    toRepetitions: last.topSetMaxRepetitions,
    weightKg: last.topWeightKg,
  );
}

FatigueSignal? _failureOnMostSets(List<AnalysisSession> sessions) {
  const sessionCount = 2;
  if (sessions.length < sessionCount) return null;
  final failing = sessions
      .skip(sessions.length - sessionCount)
      .every(
        (item) => item.ratedSets >= 2 && item.zeroRirSets * 2 > item.ratedSets,
      );
  if (!failing) return null;
  return FatigueSignal(
    kind: FatigueSignalKind.failureOnMostSets,
    sessions: sessionCount,
    zeroRirSets: sessions.last.zeroRirSets,
    ratedSets: sessions.last.ratedSets,
  );
}

/// Letzte Einheit gegen das Mittel der bis zu drei Einheiten davor.
FatigueSignal? _volumeAndStrengthDrop(List<AnalysisSession> sessions) {
  if (sessions.length < _minimumSessions) return null;
  final last = sessions.last;
  final from = sessions.length - 1 - _minimumSessions;
  final before = sessions.sublist(from < 0 ? 0 : from, sessions.length - 1);
  double mean(double Function(AnalysisSession) value) =>
      before.fold<double>(0, (sum, item) => sum + value(item)) / before.length;
  final volume = _percent(mean((item) => item.volumeKg), last.volumeKg);
  final e1rm = _percent(
    mean((item) => item.estimatedOneRepMaxKg),
    last.estimatedOneRepMaxKg,
  );
  if (volume == null || e1rm == null || volume > -20 || e1rm > -5) return null;
  return FatigueSignal(
    kind: FatigueSignalKind.volumeAndStrengthDrop,
    sessions: before.length + 1,
    volumeChangePercent: volume,
    estimatedOneRepMaxChangePercent: e1rm,
  );
}

TrainingRecommendation _recommendation(
  AnalysisSession last, {
  required ExerciseKind type,
  required ExerciseProgressStatus status,
  required bool fatigued,
  required int sinceBest,
  required int stepCents,
}) {
  final weighted =
      type == ExerciseKind.strength || type == ExerciseKind.bodyweightLoaded;
  final step = weighted ? stepCents / 100 : null;
  final logged = weighted ? last.topLoggedWeightKg : null;
  if (fatigued || status == ExerciseProgressStatus.regressing) {
    final deload = _deloadWeight(logged, stepCents);
    return TrainingRecommendation(
      kind: RecommendationKind.deload,
      suggestedWeightKg: deload,
      weightStepKg: step,
      sessionsSinceBest: sinceBest,
      weightChangePercent: _percent(logged, deload),
    );
  }
  if (status == ExerciseProgressStatus.stagnating &&
      sinceBest >= _sessionsForChangeStimulus) {
    return TrainingRecommendation(
      kind: RecommendationKind.changeStimulus,
      weightStepKg: step,
      sessionsSinceBest: sinceBest,
    );
  }
  return _doubleProgression(
    last,
    weighted: weighted,
    logged: logged,
    step: step,
    sinceBest: sinceBest,
  );
}

/// Doppelte Progression im Bereich des besten Topsatzes der letzten Einheit.
TrainingRecommendation _doubleProgression(
  AnalysisSession last, {
  required bool weighted,
  required double? logged,
  required double? step,
  required int sinceBest,
}) {
  final (low, high) = switch (last.topSetMaxRepetitions) {
    <= 5 => (3, 5),
    <= 12 => (6, 12),
    _ => (13, 20),
  };
  final reps = last.topSetMinRepetitions;
  final RecommendationKind kind;
  var weight = logged;
  int? target;
  if (reps >= high && weighted) {
    kind = RecommendationKind.increaseWeight;
    weight = (logged ?? 0) + step!;
    target = low;
  } else if (reps >= high) {
    kind = RecommendationKind.changeStimulus;
  } else if (reps < low) {
    kind = RecommendationKind.keepWeight;
    target = low;
  } else {
    kind = RecommendationKind.increaseReps;
    target = reps + 1;
  }
  return TrainingRecommendation(
    kind: kind,
    suggestedWeightKg: weight,
    suggestedRepetitions: target,
    repetitionRangeLow: low,
    repetitionRangeHigh: high,
    weightStepKg: step,
    sessionsSinceBest: sinceBest,
  );
}

/// 90 % des eingetragenen Gewichts auf ein Vielfaches der Stufe abgerundet
/// (in ganzen Cent); `null` ohne positives Ergebnis.
double? _deloadWeight(double? logged, int stepCents) {
  if (logged == null) return null;
  final target = _cents(logged) * 9 ~/ (10 * stepCents) * stepCents;
  return target > 0 ? target / 100 : null;
}

/// Gewichtete Arbeitssätze je Muskel und Übung aus den Einheiten mit Tag von
/// [from] bis [through].
Map<Muscle, Map<String, double>> analysisMuscleSets(
  Iterable<ExerciseAnalysis> analyses,
  Map<String, ExerciseMuscles> muscles,
  LocalDay from,
  LocalDay through,
) {
  final result = <Muscle, Map<String, double>>{};
  for (final analysis in analyses) {
    final exercise = muscles[analysis.exerciseId];
    if (exercise == null) continue;
    final sets = _setsBetween(analysis.sessions, from, through);
    if (sets == 0) continue;
    for (final (muscle, role) in exercise.all) {
      final byExercise = result.putIfAbsent(muscle, () => {});
      byExercise[analysis.exerciseId] =
          (byExercise[analysis.exerciseId] ?? 0) +
          (role == MuscleRole.primary ? sets : sets * 0.5);
    }
  }
  return result;
}

int _setsBetween(
  List<AnalysisSession> sessions,
  LocalDay from,
  LocalDay through,
) => sessions
    .where((item) => !item.day.isBefore(from) && !item.day.isAfter(through))
    .fold<int>(0, (sum, item) => sum + item.workingSets);

/// Summe der gewichteten Sätze eines Muskels aus [analysisMuscleSets].
double analysisMuscleTotal(
  Map<Muscle, Map<String, double>> sets,
  Muscle muscle,
) => (sets[muscle]?.values ?? const <double>[]).fold<double>(
  0,
  (sum, value) => sum + value,
);

/// Gewichtete Sätze je Muskel in erster und zweiter Zeitraumhälfte, einmal je
/// Analyse gerechnet. Der Zeitraum wird bei Tage / 2 (abgerundet) geteilt; die
/// erste Hälfte hat so viele Tage, die zweite den Rest.
class AnalysisHalves {
  const AnalysisHalves(
    this.first,
    this.second,
    this.firstDays,
    this.secondDays,
  );

  factory AnalysisHalves.of(
    List<ExerciseAnalysis> analyses,
    Map<String, ExerciseMuscles> muscles,
    LocalDay start,
    LocalDay today,
  ) {
    final days = start.daysUntil(today) + 1;
    final firstDays = days ~/ 2;
    final middle = start.addDays(firstDays);
    return AnalysisHalves(
      analysisMuscleSets(analyses, muscles, start, middle.addDays(-1)),
      analysisMuscleSets(analyses, muscles, middle, today),
      firstDays,
      days - firstDays,
    );
  }

  final Map<Muscle, Map<String, double>> first;
  final Map<Muscle, Map<String, double>> second;
  final int firstDays;
  final int secondDays;
}

/// Gründe einer stagnierenden oder sinkenden Übung. Die Regeln stehen in
/// `contracts/fixtures/training-analysis.json`.
List<AnalysisCause> analysisCausesOf(
  ExerciseAnalysis analysis,
  List<ExerciseAnalysis> all,
  TrainingAnalysisOverall overall,
  Map<String, ExerciseMuscles> muscles,
  AnalysisHalves halves,
) {
  if (analysis.status != ExerciseProgressStatus.stagnating &&
      analysis.status != ExerciseProgressStatus.regressing) {
    return const [];
  }
  final own = muscles[analysis.exerciseId];
  return [
    if (own != null) ...[
      ..._volumeCauses(own, halves),
      ..._sharedFatigue(analysis, own, all, muscles),
    ],
    if (overall.fatigued)
      AnalysisCause(
        kind: AnalysisCauseKind.overallFatigue,
        exercisesWithFatigue: overall.exercisesWithFatigue,
        eligibleExercises: overall.eligibleExercises,
      ),
  ];
}

const _causeThresholdPercent = 20.0;

List<AnalysisCause> _volumeCauses(ExerciseMuscles own, AnalysisHalves halves) =>
    [
      for (final (muscle, role) in own.all)
        ?_volumeCause(
          muscle,
          role,
          (analysisMuscleTotal(halves.first, muscle), halves.firstDays),
          (analysisMuscleTotal(halves.second, muscle), halves.secondDays),
        ),
    ];

/// Halbe mit (Sätze, Tage).
AnalysisCause? _volumeCause(
  Muscle muscle,
  MuscleRole role,
  (double, int) first,
  (double, int) second,
) {
  final (firstSets, firstDays) = first;
  final (secondSets, secondDays) = second;
  // Sätze je Tag ohne periodische Division: (zweite / Tage) / (erste / Tage).
  final change = _percent(firstSets * secondDays, secondSets * firstDays);
  if (change == null) return null;
  final AnalysisCauseKind kind;
  if (change <= -_causeThresholdPercent) {
    kind = AnalysisCauseKind.muscleVolumeDecreased;
  } else if (change >= _causeThresholdPercent) {
    kind = AnalysisCauseKind.muscleVolumeIncreased;
  } else {
    return null;
  }
  return AnalysisCause(
    kind: kind,
    muscle: muscle,
    role: role,
    firstHalfSetsPerWeek: firstSets * 7 / firstDays,
    secondHalfSetsPerWeek: secondSets * 7 / secondDays,
    changePercent: change,
  );
}

/// Andere Übungen mit mindestens drei Trend-Einheiten und Ermüdungssignal,
/// die einen Hauptmuskel teilen.
List<AnalysisCause> _sharedFatigue(
  ExerciseAnalysis analysis,
  ExerciseMuscles own,
  List<ExerciseAnalysis> all,
  Map<String, ExerciseMuscles> muscles,
) {
  final found = <(ExerciseAnalysis, Muscle)>[];
  for (final item in all) {
    if (item.exerciseId == analysis.exerciseId ||
        item.trendSessions < _minimumSessions ||
        item.fatigueSignals.isEmpty) {
      continue;
    }
    final other = muscles[item.exerciseId];
    if (other == null) continue;
    for (final muscle in own.primary) {
      if (other.primary.contains(muscle)) {
        found.add((item, muscle));
        break;
      }
    }
  }
  found.sort((a, b) {
    final byName = a.$1.name.compareTo(b.$1.name);
    return byName != 0 ? byName : a.$1.exerciseId.compareTo(b.$1.exerciseId);
  });
  return [
    for (final (item, muscle) in found)
      AnalysisCause(
        kind: AnalysisCauseKind.sharedMuscleFatigue,
        muscle: muscle,
        role: MuscleRole.primary,
        otherExerciseId: item.exerciseId,
        otherExerciseName: item.name,
      ),
  ];
}
