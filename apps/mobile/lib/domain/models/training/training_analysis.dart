import '../body/body_tracking.dart';
import '../health/daily_recovery.dart';
import '../health/recovery_baseline.dart';
import 'exercise_alternatives.dart';
import 'exercise_catalog_model.dart';
import 'muscle_volume.dart' show MuscleRole;
import 'muscles.dart';
import 'training_plan_model.dart';
import 'training_schedule.dart';
import 'training_statistics.dart';
import 'training_trends.dart';
import 'workout_model.dart';

export 'training_plan_model.dart' show RepetitionRange;

/// Entwicklung einer Übung im Zeitraum, gemessen am geschätzten 1RM.
enum ExerciseProgressStatus {
  progressing,
  stagnating,
  regressing,
  insufficientData,

  /// Wäre [stagnating], aber das Körperziel ist Erhalt oder Cut, wo Halten
  /// das Ziel ist.
  holding,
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

  /// Gewicht und Wiederholungen des letzten Topsatzes halten; nur bei den
  /// Körperzielen Erhalt und Cut.
  hold,
}

/// Körperziel und Grund einer Empfehlung [RecommendationKind.hold].
typedef HoldBasis = ({BodyGoalKind goal, HoldReason reason});

/// Warum [RecommendationKind.hold] den letzten Topsatz hält.
enum HoldReason {
  /// Cut, im Wiederholungsbereich unter dem oberen Ende.
  inRange,

  /// Erhalt oder Cut, 1RM um weniger als 10 % gesunken, ohne Ermüdungssignal.
  slightDecline,
}

/// Bei Erhalt und Cut führt ein Rückgang ohne Ermüdungssignal erst ab dieser
/// 1RM-Änderung in Prozent zum Deload (konservative Gainer-Heuristik).
const _deloadDeclinePercent = -10.0;

/// Warum heute keine Gewichtssteigerung vorgeschlagen wird (konservative
/// Gainer-Heuristiken).
sealed class DayBrake {
  const DayBrake();

  /// Eine kurze Nacht geht vor; sonst Ruhepuls und HRV, wenn beide auffällig
  /// schlechter sind. Ohne Werte keine Bremse: fehlend ist nicht 0.
  static DayBrake? _of(RecoveryAssessment day) {
    if (day.sleep.value case final minutes?
        when minutes <= shortNightSleepMinutes) {
      return SleepBrake(minutes);
    }
    if (!day.heartRateAndHrvWorse) return null;
    return RecoveryBrake(
      restingHeartRateBpm: day.restingHeartRate.value!,
      averageRestingHeartRateBpm: day.restingHeartRate.average!,
      hrvSdnnMs: day.hrvSdnn.value!,
      averageHrvSdnnMs: day.hrvSdnn.average!,
    );
  }
}

final class SleepBrake extends DayBrake {
  const SleepBrake(this.sleepMinutes);

  final int sleepMinutes;
}

/// Ruhepuls und HRV (SDNN) des Tages mit dem eigenen Schnitt.
final class RecoveryBrake extends DayBrake {
  const RecoveryBrake({
    required this.restingHeartRateBpm,
    required this.averageRestingHeartRateBpm,
    required this.hrvSdnnMs,
    required this.averageHrvSdnnMs,
  });

  final int restingHeartRateBpm;
  final int averageRestingHeartRateBpm;
  final int hrvSdnnMs;
  final int averageHrvSdnnMs;

  /// „Ruhepuls 62 bpm (Schnitt 56)“ und „HRV 38 ms (Schnitt 52)“, verbunden mit
  /// [separator].
  String text(String separator) =>
      'Ruhepuls $restingHeartRateBpm bpm (Schnitt $averageRestingHeartRateBpm)'
      '$separator'
      'HRV $hrvSdnnMs ms (Schnitt $averageHrvSdnnMs)';
}

/// Optionale Eingaben von [TrainingAnalysis.compute].
class TrainingAnalysisOptions {
  const TrainingAnalysisOptions({
    this.index,
    this.bodyGoals = const [],
    this.recoveryDays = const [],
    this.dayBrakes = true,
    this.plans = const [],
    this.planIds = const [],
  });

  /// Index des Katalogs, wenn der Aufrufer ihn schon gebaut hat.
  final ExerciseCatalogIndex? index;

  /// Körperziele des Nutzers; maßgeblich ist [activeBodyGoalKind].
  final List<BodyGoal> bodyGoals;

  /// Erholungswerte aus Apple Health; mindestens der Analysetag und die 28 Tage
  /// davor.
  final List<DailyRecoveryDay> recoveryDays;

  /// Ob Schlaf sowie Ruhepuls und HRV „Gewicht erhöhen“ bremsen. Aus für den
  /// Ausblick nach dem Training: Die Bremsen gelten nur für den Analysetag.
  final bool dayBrakes;

  /// Trainingspläne mit ihren Wiederholungszielen, auch archivierte.
  final List<TrainingPlanModel> plans;

  /// Gewählter Plan, etwa der des laufenden Trainings; bei mehreren gilt je
  /// Übung der erste mit ihr. Siehe [PlanTarget.of].
  final List<String> planIds;
}

/// Wiederholungsziel, das bei einer Übung den geschätzten Bereich der
/// doppelten Progression ersetzt.
class PlanTarget {
  const PlanTarget({
    required this.planId,
    required this.range,
    required this.ownSessionsOnly,
  });

  /// Maßgeblich ist der erste gewählte Plan aus [chosenPlanIds] mit der Übung
  /// (auch archiviert), sonst der einzige nicht archivierte Plan mit ihr. Ohne
  /// solchen Plan oder ohne Ziel darin `null`.
  static PlanTarget? of(
    String exerciseId,
    List<TrainingPlanModel> plans,
    List<String> chosenPlanIds,
  ) {
    final holding = [
      for (final plan in plans)
        if (plan.entries.any((entry) => entry.exerciseId == exerciseId)) plan,
    ];
    final active = [
      for (final plan in holding)
        if (!plan.isArchived) plan,
    ];
    final decisive =
        [
          for (final id in chosenPlanIds)
            ...holding.where((plan) => plan.planId == id),
        ].firstOrNull ??
        (active.length == 1 ? active.single : null);
    if (decisive == null) return null;
    final range = planRepetitionTarget(decisive, exerciseId);
    return range == null
        ? null
        : PlanTarget(
            planId: decisive.planId,
            range: range,
            ownSessionsOnly: active.any(
              (plan) => plan.planId != decisive.planId,
            ),
          );
  }

  final String planId;
  final RepetitionRange range;

  /// Ein weiterer aktiver Plan enthält die Übung: Dann zählen für den
  /// Vergleich nur Einheiten aus diesem Plan.
  final bool ownSessionsOnly;
}

/// Ziel, nach dem die Analyse von [today] rechnet: unter den nicht beendeten
/// Zielen mit Starttag bis [today] das mit dem spätesten Start; sonst `null`.
BodyGoalKind? activeBodyGoalKind(List<BodyGoal> goals, LocalDay today) {
  final iso = today.toIso();
  BodyGoal? active;
  for (final goal in goals) {
    if (goal.endedAtUtc != null || goal.startDate.compareTo(iso) > 0) continue;
    if (active == null || goal.startDate.compareTo(active.startDate) > 0) {
      active = goal;
    }
  }
  return active?.kind;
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
    required this._workout,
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

  final ({String id, String? planId}) _workout;

  String get workoutId => _workout.id;

  /// Plan, aus dem das Training gestartet wurde; `null` bei freiem oder
  /// wiederholtem Training.
  String? get sourcePlanId => _workout.planId;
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
    this.range,
    this.weightStepKg,
    this.sessionsSinceBest = 0,
    this.weightChangePercent,
    this.brake,
    this.hold,
    this.alternatives = const [],
  });

  final RecommendationKind kind;
  final double? suggestedWeightKg;
  final int? suggestedRepetitions;

  /// Wiederholungsbereich der doppelten Progression: Ziel des Plans, sonst
  /// 3–5, 6–12 oder 13–20; `null` bei Deload und „Reiz wechseln“ aus Stagnation.
  final RepetitionRange? range;
  final double? weightStepKg;

  int? get repetitionRangeLow => range?.low;
  int? get repetitionRangeHigh => range?.high;
  final int sessionsSinceBest;

  /// Änderung des Gewichts beim Deload in Prozent (auf zwei Stellen gerundet).
  final double? weightChangePercent;

  /// Was heute aus „Gewicht erhöhen“ „Gewicht halten“ gemacht hat; sonst
  /// `null`.
  final DayBrake? brake;

  /// Schlafdauer der letzten Nacht, wenn die Schlafbremse greift.
  int? get sleepMinutes => switch (brake) {
    SleepBrake(:final sleepMinutes) => sleepMinutes,
    _ => null,
  };

  /// Ruhepuls und HRV mit Schnitt, wenn die Erholungsbremse greift.
  RecoveryBrake? get recovery => switch (brake) {
    final RecoveryBrake value => value,
    _ => null,
  };

  /// Bei [RecommendationKind.hold] das Körperziel (Erhalt oder Cut) und der
  /// Grund; sonst `null`.
  final HoldBasis? hold;

  BodyGoalKind? get bodyGoal => hold?.goal;
  HoldReason? get holdReason => hold?.reason;

  /// Bei „Reiz wechseln“ bis zu drei Alternativen nach Muskelüberschneidung
  /// ([rankExerciseAlternatives]); sonst oder ohne Katalogeintrag leer.
  final List<ExerciseAlternative> alternatives;

  TrainingRecommendation _withAlternatives(List<ExerciseAlternative> value) =>
      TrainingRecommendation(
        kind: kind,
        suggestedWeightKg: suggestedWeightKg,
        suggestedRepetitions: suggestedRepetitions,
        range: range,
        weightStepKg: weightStepKg,
        sessionsSinceBest: sessionsSinceBest,
        weightChangePercent: weightChangePercent,
        brake: brake,
        hold: hold,
        alternatives: value,
      );

  /// „Gewicht halten“ mit dem Topsatz von [session] wegen [value].
  TrainingRecommendation _braked(AnalysisSession session, DayBrake value) =>
      TrainingRecommendation(
        kind: RecommendationKind.keepWeight,
        suggestedWeightKg: session.topLoggedWeightKg,
        suggestedRepetitions: session.topSetMinRepetitions,
        range: range,
        weightStepKg: weightStepKg,
        sessionsSinceBest: sessionsSinceBest,
        weightChangePercent: weightChangePercent,
        brake: value,
        alternatives: alternatives,
      );

  /// Begründung auf Deutsch, gleich formuliert wie auf dem Server.
  /// [formatWeight] formatiert Gewichte, Standard „92,5 kg“.
  String text({String Function(double kg)? formatWeight}) {
    final format = formatWeight ?? (kg) => '${formatAnalysisNumber(kg)} kg';
    final single = repetitionRangeLow == repetitionRangeHigh;
    final range = switch (this.range) {
      final value? => repetitionRangeLabel(value),
      null => '',
    };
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
      RecommendationKind.keepWeight when recovery != null =>
        'Gewicht halten: ${recovery!.text(' und ')} deutlich schlechter als '
            'dein Schnitt.',
      RecommendationKind.keepWeight =>
        'Unter $repetitionRangeLow Wdh.${single ? '' : ' im Bereich $range'}: '
            '${weight ?? 'Belastung'} halten, bis alle Sätze $reps Wdh. '
            'schaffen.',
      RecommendationKind.hold => _holdText(weight, reps),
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

extension on TrainingRecommendation {
  String _holdText(String? weight, int? reps) {
    final goal = bodyGoal == BodyGoalKind.maintain ? 'Im Erhalt' : 'Im Cut';
    final target = weight == null ? '$reps Wdh.' : '$weight mit $reps Wdh.';
    return holdReason == HoldReason.slightDecline
        ? '$goal ist ein leichter Rückgang normal: $target halten.'
        : '$goal: $target halten. Mehr Wdh. sind ein Plus.';
  }
}

/// Mittel des 1RM im ersten und letzten Drittel der Einheiten.
typedef OneRepMaxTrend = ({
  double? firstKg,
  double? lastKg,
  double? changePercent,
});

/// Wie sich ein Plan-Ziel auf die Empfehlung auswirkt: Plan des Ziels und die
/// verglichene Einheit, `null` ohne Einheit aus dem Plan.
typedef PlanProgression = ({String? planId, AnalysisSession? session});

class ExerciseAnalysis {
  const ExerciseAnalysis({
    required this.exerciseId,
    required this.name,
    required this.exerciseType,
    required this.sessions,
    required this.bestEstimatedOneRepMaxKg,
    required this.sessionsSinceBest,
    required this._oneRepMax,
    required this.topWeightChangePercent,
    required this.topRepetitionsChange,
    required this.volumeChangePercent,
    required this.volumePerWeekKg,
    required this.workingSetsPerWeek,
    required this.status,
    required this.fatigueSignals,
    required this.recommendation,
    this.causes = const [],
    required this._progression,
  });

  final String exerciseId;
  final String name;
  final ExerciseKind exerciseType;

  /// Alle Einheiten im Zeitraum, mindestens eine.
  final List<AnalysisSession> sessions;
  final double? bestEstimatedOneRepMaxKg;
  final int sessionsSinceBest;

  final OneRepMaxTrend _oneRepMax;

  double? get estimatedOneRepMaxFirstKg => _oneRepMax.firstKg;
  double? get estimatedOneRepMaxLastKg => _oneRepMax.lastKg;
  double? get estimatedOneRepMaxChangePercent => _oneRepMax.changePercent;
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

  final PlanProgression _progression;

  /// Plan, dessen Wiederholungsziel für die Übung gilt ([PlanTarget]); sonst
  /// `null`.
  String? get targetPlanId => _progression.planId;

  /// Das Ziel braucht eine Einheit aus seinem Plan, im Zeitraum gibt es keine:
  /// Die Empfehlung rechnet dann ohne Ziel ([suggestsForPlan]).
  bool get planTargetWithoutSession => _progression.session == null;

  /// Einheit, von der doppelte Progression und „Halten“ ausgehen: die letzte,
  /// außer ein Plan-Ziel verlangt eine andere.
  AnalysisSession get progressionSession =>
      _progression.session ?? sessions.last;

  /// Ob die Empfehlung zu einem Training aus dem gewählten Plan passt. Ohne
  /// Einheit aus dem Plan beruhte ein Vorschlag für Gewicht oder
  /// Wiederholungen auf dem Training eines anderen Plans; Deload und „Reiz
  /// wechseln“ aus Stagnation gelten für die Übung insgesamt.
  bool get suggestsForPlan =>
      !planTargetWithoutSession || recommendation.range == null;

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
    oneRepMax: _oneRepMax,
    topWeightChangePercent: topWeightChangePercent,
    topRepetitionsChange: topRepetitionsChange,
    volumeChangePercent: volumeChangePercent,
    volumePerWeekKg: volumePerWeekKg,
    workingSetsPerWeek: workingSetsPerWeek,
    status: status,
    fatigueSignals: fatigueSignals,
    recommendation: recommendation,
    causes: causes,
    progression: _progression,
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

/// Arbeitssätze einer Übung in einem Training. Anders als die Einheiten der
/// Analysen auch für Übungen auf Zeit oder Strecke: Sie haben keine Analyse,
/// trainieren aber ihre Muskeln.
class AnalysisLoad {
  const AnalysisLoad({
    required this.exerciseId,
    required this.day,
    required this.workingSets,
    this.volumeKg = 0,
  });

  final String exerciseId;
  final LocalDay day;
  final int workingSets;
  final double volumeKg;
}

/// Version der Regeln der Trainingsanalyse; der Server meldet dieselbe.
/// v5: Wiederholungsziel des Trainingsplans;
/// v4: Erholungsbremse und Schlaf aus Apple Health;
/// v3: Status und Empfehlung nach dem aktiven Körperziel (gehalten, halten);
/// v2: Deload auf die Stufe abgerundet und Schlafbremse; v1 war das
/// unversionierte Verhalten.
const trainingAnalysisAlgorithmVersion = 'training-analysis-v5';

/// Höchstens so viele Minuten Schlaf am Analysetag bremsen eine
/// Gewichtssteigerung (konservative Gainer-Heuristik).
const shortNightSleepMinutes = 360;

/// „5 h 40 min“, volle Stunden „6 h“, unter einer Stunde „45 min“.
String formatSleepDuration(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest min';
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}

/// Trainingsanalyse eines Zeitraums. Die Regeln stehen in
/// `contracts/fixtures/training-analysis.json`; der Server rechnet sie gleich
/// (`get_training_analysis`). Prozentwerte werden vor jedem Vergleich mit
/// einer Schwelle auf zwei Stellen gerundet, damit `double` und `decimal`
/// gleich entscheiden.
class TrainingAnalysis {
  const TrainingAnalysis({
    required this.period,
    required this.start,
    required this.today,
    required this.exercises,
    required this.overall,
    this.loads = const [],
    this.bodyGoal,
  });

  final TrendPeriod period;
  final LocalDay start;
  final LocalDay today;
  final List<ExerciseAnalysis> exercises;
  final TrainingAnalysisOverall overall;

  /// Arbeitssätze aller Übungen im Zeitraum, für Wochensätze und Anteile je
  /// Muskel.
  final List<AnalysisLoad> loads;

  /// Berücksichtigtes Körperziel ([activeBodyGoalKind]); `null` ohne Ziel.
  final BodyGoalKind? bodyGoal;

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
    TrainingAnalysisOptions options = const TrainingAnalysisOptions(),
  }) {
    final goal = activeBodyGoalKind(options.bodyGoals, today);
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
        if (collector.hasAnalysis)
          collector.analyze(
            days,
            goal,
            PlanTarget.of(collector.exerciseId, options.plans, options.planIds),
          ),
    ]..sort(_byLastSession);
    final loads = [
      for (final collector in collectors.values) ...collector.loads,
    ];
    final overall = _overall(analyses, loads, start, today);
    final index = options.index ?? ExerciseCatalogIndex.of(catalog);
    return TrainingAnalysis(
      period: period,
      start: start,
      today: today,
      exercises: _link(
        analyses,
        overall,
        index,
        AnalysisHalves.of(loads, index.muscles, start, today),
        options.dayBrakes
            ? DayBrake._of(
                RecoveryAssessment.of(
                  today,
                  checkIns: checkIns,
                  recoveryDays: options.recoveryDays,
                ),
              )
            : null,
      ),
      overall: overall,
      loads: loads,
      bodyGoal: goal,
    );
  }

  /// Ergänzt Gründe, bei „Reiz wechseln“ Alternativen aus dem Katalog und
  /// wendet die Bremse des Tages an.
  static List<ExerciseAnalysis> _link(
    List<ExerciseAnalysis> analyses,
    TrainingAnalysisOverall overall,
    ExerciseCatalogIndex catalog,
    AnalysisHalves halves,
    DayBrake? brake,
  ) {
    return [
      for (final item in analyses)
        item._linked(
          analysisCausesOf(item, analyses, overall, catalog.muscles, halves),
          _withBrake(
            item,
            _withAlternatives(item, catalog.find(item.exerciseId), catalog),
            brake,
          ),
        ),
    ];
  }

  /// Mit [brake] wird aus „Gewicht erhöhen“ „Gewicht halten“ mit Gewicht und
  /// Wiederholungen des Topsatzes, von dem sie ausging; alles andere bleibt.
  static TrainingRecommendation _withBrake(
    ExerciseAnalysis item,
    TrainingRecommendation recommendation,
    DayBrake? brake,
  ) => brake == null || recommendation.kind != RecommendationKind.increaseWeight
      ? recommendation
      : recommendation._braked(item.progressionSession, brake);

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
      collector.endWorkout(workout, day);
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
    List<AnalysisLoad> loads,
    LocalDay start,
    LocalDay today,
  ) {
    final days = start.daysUntil(today) + 1;
    final count = (days + 6) ~/ 7;
    final volume = List<double>.filled(count, 0);
    final sets = List<int>.filled(count, 0);
    for (final load in loads) {
      final index = start.daysUntil(load.day) ~/ 7;
      volume[index] += load.volumeKg;
      sets[index] += load.workingSets;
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
  final List<AnalysisLoad> loads = [];
  var _currentBodyweightMissing = false;
  var _currentTimedSets = 0;
  var _timed = false;
  String _name = '';
  ExerciseKind _type = ExerciseKind.strength;

  /// Falsch ohne Einheit in Wiederholungen und wenn der jüngste erfasste Block
  /// Zeit oder Strecke misst: Last und Wiederholungen sagen dann nichts mehr
  /// über die Übung.
  bool get hasAnalysis => _sessions.isNotEmpty && !_timed;

  void addBlock(WorkoutBlock block, ExerciseStats stats) {
    _name = block.exerciseNameSnapshot;
    if (!block.exerciseTypeSnapshot.hasRepetitions) {
      _currentTimedSets += stats.timedSets.length;
      if (stats.timedSets.isNotEmpty) _timed = true;
      return;
    }
    _type = block.exerciseTypeSnapshot;
    if (stats.sets.isNotEmpty) _timed = false;
    if (stats.bodyweightMissing) _currentBodyweightMissing = true;
    for (final result in stats.sets) {
      _current.add(_WorkingSet(result));
      if (result.set.weightKg case final logged?) {
        _loggedCents.add(_cents(logged));
      }
    }
  }

  void endWorkout(Workout workout, LocalDay day) {
    if (_currentTimedSets > 0) {
      loads.add(
        AnalysisLoad(
          exerciseId: exerciseId,
          day: day,
          workingSets: _currentTimedSets,
        ),
      );
      _currentTimedSets = 0;
    }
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
        workout: (id: workout.workoutId, planId: workout.sourcePlanId),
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
    loads.add(
      AnalysisLoad(
        exerciseId: exerciseId,
        day: day,
        workingSets: _current.length,
        volumeKg: _sessions.last.volumeKg,
      ),
    );
    _current.clear();
    _currentBodyweightMissing = false;
  }

  ExerciseAnalysis analyze(int days, BodyGoalKind? goal, PlanTarget? target) {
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
    final holdingGoal =
        goal == BodyGoalKind.maintain || goal == BodyGoalKind.cut ? goal : null;
    var status = _statusOf(trend.length, e1rmChange, sinceBest);
    if (holdingGoal != null && status == ExerciseProgressStatus.stagnating) {
      status = ExerciseProgressStatus.holding;
    }
    final fatigue = _fatigueSignals(trend);
    final compared = _comparedSession(target);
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
      oneRepMax: (
        firstKg: e1rm.first,
        lastKg: e1rm.last,
        changePercent: e1rmChange,
      ),
      topWeightChangePercent: _percent(topWeight.first, topWeight.last),
      topRepetitionsChange: firstReps != null && lastReps != null
          ? lastReps - firstReps
          : null,
      volumeChangePercent: _percent(volume.first, volume.last),
      volumePerWeekKg:
          _sessions.fold<double>(0, (sum, item) => sum + item.volumeKg) *
          7 /
          days,
      workingSetsPerWeek:
          _sessions.fold<int>(0, (sum, item) => sum + item.workingSets) *
          7 /
          days,
      status: status,
      fatigueSignals: fatigue,
      recommendation: _recommendation(
        _sessions.last,
        type: _type,
        state: (
          status: status,
          fatigued: fatigue.isNotEmpty,
          e1rmChange: e1rmChange,
          holdingGoal: holdingGoal,
          progression: (
            session: compared ?? _sessions.last,
            target: compared == null ? null : target?.range,
          ),
        ),
        sinceBest: sinceBest,
        stepCents: _stepCents(),
      ),
      progression: (planId: target?.planId, session: compared),
    );
  }

  /// Letzte Einheit, die mit dem Ziel verglichen wird. Enthält ein weiterer
  /// aktiver Plan die Übung, darf dessen schwerer Tag nicht über den Vorschlag
  /// des leichten Plans entscheiden; ohne eigene Einheit null.
  AnalysisSession? _comparedSession(PlanTarget? target) =>
      target != null && target.ownSessionsOnly
      ? _sessions.where((item) => item.sourcePlanId == target.planId).lastOrNull
      : _sessions.last;

  /// Einheiten nach der ersten mit dem höchsten 1RM.
  static int _sessionsSinceBest(List<AnalysisSession> trend) {
    final best = _maxOrNull(trend.map((item) => item.estimatedOneRepMaxKg));
    if (best == null) return 0;
    final index = trend.indexWhere(
      (item) => compareStatisticsValues(item.estimatedOneRepMaxKg, best) == 0,
    );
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

/// Einheit, von der doppelte Progression und „Halten“ ausgehen, und das
/// Wiederholungsziel des Plans; ohne Ziel folgt der Bereich aus der Einheit.
typedef _Progression = ({AnalysisSession session, RepetitionRange? target});

/// Eingaben der Empfehlung neben der letzten Einheit; `holdingGoal` ist
/// Erhalt oder Cut, sonst `null`.
typedef _RecommendationState = ({
  ExerciseProgressStatus status,
  bool fatigued,
  double? e1rmChange,
  BodyGoalKind? holdingGoal,
  _Progression progression,
});

TrainingRecommendation _recommendation(
  AnalysisSession last, {
  required ExerciseKind type,
  required _RecommendationState state,
  required int sinceBest,
  required int stepCents,
}) {
  final weighted =
      type == ExerciseKind.strength || type == ExerciseKind.bodyweightLoaded;
  final step = weighted ? stepCents / 100 : null;
  final compared = state.progression.session;
  final logged = weighted ? compared.topLoggedWeightKg : null;
  final status = state.status;
  final goal = state.holdingGoal;
  final change = state.e1rmChange;
  if (!state.fatigued &&
      status == ExerciseProgressStatus.regressing &&
      goal != null &&
      change != null &&
      change > _deloadDeclinePercent) {
    return _hold(
      _doubleProgression(
        state.progression,
        weighted: weighted,
        logged: logged,
        step: step,
        sinceBest: sinceBest,
      ),
      (weight: logged, repetitions: compared.topSetMinRepetitions),
      goal,
      HoldReason.slightDecline,
    );
  }
  if (state.fatigued || status == ExerciseProgressStatus.regressing) {
    final lastLogged = weighted ? last.topLoggedWeightKg : null;
    final deload = _deloadWeight(lastLogged, stepCents);
    return TrainingRecommendation(
      kind: RecommendationKind.deload,
      suggestedWeightKg: deload,
      weightStepKg: step,
      sessionsSinceBest: sinceBest,
      weightChangePercent: _percent(lastLogged, deload),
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
  final result = _doubleProgression(
    state.progression,
    weighted: weighted,
    logged: logged,
    step: step,
    sinceBest: sinceBest,
  );
  return goal == BodyGoalKind.cut &&
          result.kind == RecommendationKind.increaseReps
      ? _hold(
          result,
          (weight: logged, repetitions: compared.topSetMinRepetitions),
          goal!,
          HoldReason.inRange,
        )
      : result;
}

/// „Halten“ mit [target] (eingetragenes Topgewicht und kleinste Topsatz-Wdh.
/// der Vergleichseinheit); Bereich und Stufe aus [progression].
TrainingRecommendation _hold(
  TrainingRecommendation progression,
  ({double? weight, int repetitions}) target,
  BodyGoalKind goal,
  HoldReason reason,
) => TrainingRecommendation(
  kind: RecommendationKind.hold,
  suggestedWeightKg: target.weight,
  suggestedRepetitions: target.repetitions,
  range: progression.range,
  weightStepKg: progression.weightStepKg,
  sessionsSinceBest: progression.sessionsSinceBest,
  hold: (goal: goal, reason: reason),
);

/// Doppelte Progression im Ziel des Plans, sonst im Bereich des besten
/// Topsatzes der Einheit.
TrainingRecommendation _doubleProgression(
  _Progression progression, {
  required bool weighted,
  required double? logged,
  required double? step,
  required int sinceBest,
}) {
  final (:session, target: planTarget) = progression;
  final range =
      planTarget ??
      switch (session.topSetMaxRepetitions) {
        <= 5 => (low: 3, high: 5),
        <= 12 => (low: 6, high: 12),
        _ => (low: 13, high: 20),
      };
  final (:low, :high) = range;
  final reps = session.topSetMinRepetitions;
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
    range: range,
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

/// Gewichtete Arbeitssätze je Muskel und Übung aus [loads] mit Tag von
/// [from] bis [through].
Map<Muscle, Map<String, double>> analysisMuscleSets(
  Iterable<AnalysisLoad> loads,
  Map<String, ExerciseMuscles> muscles,
  LocalDay from,
  LocalDay through,
) {
  final result = <Muscle, Map<String, double>>{};
  for (final load in loads) {
    final exercise = muscles[load.exerciseId];
    if (exercise == null ||
        load.day.isBefore(from) ||
        load.day.isAfter(through)) {
      continue;
    }
    final sets = load.workingSets;
    for (final (muscle, role) in exercise.all) {
      final byExercise = result.putIfAbsent(muscle, () => {});
      byExercise[load.exerciseId] =
          (byExercise[load.exerciseId] ?? 0) +
          (role == MuscleRole.primary ? sets : sets * 0.5);
    }
  }
  return result;
}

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
    List<AnalysisLoad> loads,
    Map<String, ExerciseMuscles> muscles,
    LocalDay start,
    LocalDay today,
  ) {
    final days = start.daysUntil(today) + 1;
    final firstDays = days ~/ 2;
    final middle = start.addDays(firstDays);
    return AnalysisHalves(
      analysisMuscleSets(loads, muscles, start, middle.addDays(-1)),
      analysisMuscleSets(loads, muscles, middle, today),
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
