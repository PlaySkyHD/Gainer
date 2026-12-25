import '../body/body_goal_progress.dart';
import '../body/body_tracking.dart';
import '../nutrition/day_target.dart';
import '../nutrition/nutrition.dart';
import '../nutrition/nutrition_averages.dart';
import '../training/exercise_catalog_model.dart';
import '../training/training_schedule.dart';
import '../training/training_statistics.dart';
import '../training/training_trends.dart';
import '../training/workout_input.dart';
import '../training/workout_model.dart';

/// Körperziel mit dem lokalen Tag, an dem es endete (`YYYY-MM-DD`); null,
/// solange es aktiv ist.
typedef WeekReviewGoal = ({BodyGoalTarget goal, String? endedOn});

/// Cardio-Einheit mit der Zeit im Zielbereich (`CardioAnalysis.timeInZone`)
/// und der Summe ihrer Pausen.
typedef WeekReviewCardioSession = ({
  DateTime startedAtUtc,
  DateTime endedAtUtc,
  Duration paused,
  Duration timeInZone,
  bool deleted,
});

/// Wert eines lokalen Tages (`YYYY-MM-DD`): Schritte oder Milliliter Wasser.
typedef WeekReviewDayValue = ({String date, int value});

/// Alles, was [computeWeekReview] liest; alle Daten gehören einem Konto.
final class WeekReviewInput {
  const WeekReviewInput({
    required this.weekStart,
    this.workouts = const [],
    this.catalog = const [],
    this.weeklyGoal,
    this.nutritionDays = const [],
    this.nutritionTargets,
    this.projection,
    this.checkIns = const [],
    this.bodyGoals = const [],
    this.cardioSessions = const [],
    this.dailySteps = const [],
    this.water = const [],
    this.activity = ActivityHistory.empty,
    this.dayOf = localDayOfUtc,
  });

  /// Montag der Woche.
  final LocalDay weekStart;

  /// Alle Trainings; nur gezählte (beendet, nicht gelöscht) gehen ein.
  final List<Workout> workouts;

  /// Katalog für Faktoren und Namen; ohne Eintrag gilt der Name im Training.
  final List<CatalogExercise> catalog;

  /// Wochenziel dieser Woche in Trainingstagen; null ohne Ziel.
  final int? weeklyGoal;

  final List<NutritionDay> nutritionDays;
  final NutritionTargetSchedule? nutritionTargets;

  /// Rhythmus für die automatische Tagesart; ohne Wert zählt jeder Tag ohne
  /// Festlegung als Ruhetag (wie beim Ernährungsdurchschnitt).
  final TrainingScheduleProjection? projection;

  final List<DailyCheckIn> checkIns;
  final List<WeekReviewGoal> bodyGoals;
  final List<WeekReviewCardioSession> cardioSessions;

  /// Schritte der Tagesaktivität je lokalem Tag.
  final List<WeekReviewDayValue> dailySteps;

  /// Gespeicherte Wassermenge je lokalem Tag in ml.
  final List<WeekReviewDayValue> water;

  /// Aktive Energie und gewählte Tagesarten für den Aktivitätsausgleich im
  /// Kalorienziel; leer ohne Tagesaktivität.
  final ActivityHistory activity;

  /// Lokaler Tag eines UTC-Zeitpunkts (Training, Cardio).
  final LocalDay Function(DateTime utc) dayOf;

  /// Dieselben Daten für die Woche ab [monday].
  WeekReviewInput forWeek(LocalDay monday) => WeekReviewInput(
    weekStart: monday,
    workouts: workouts,
    catalog: catalog,
    weeklyGoal: projection?.schedule == null
        ? weeklyGoal
        : projection!.weeklyGoalOf(monday),
    nutritionDays: nutritionDays,
    nutritionTargets: nutritionTargets,
    projection: projection,
    checkIns: checkIns,
    bodyGoals: bodyGoals,
    cardioSessions: cardioSessions,
    dailySteps: dailySteps,
    water: water,
    activity: activity,
    dayOf: dayOf,
  );

  /// Frühester Tag mit Training, Ernährungseintrag, Gewicht, Cardio,
  /// Schritten oder Wasser; null ohne Daten.
  LocalDay? get firstDayWithData {
    LocalDay? first;
    for (final day in [..._activityDays, ..._enteredDays]) {
      if (first == null || day.isBefore(first)) first = day;
    }
    return first;
  }

  /// Tage mit gezähltem Training oder Cardio-Einheit.
  Iterable<LocalDay> get _activityDays => [
    for (final workout in workouts.where(isCountedWorkout))
      dayOf(workout.startedAtUtc),
    for (final session in cardioSessions.where((item) => !item.deleted))
      dayOf(session.startedAtUtc),
  ];

  /// Tage mit Ernährungseintrag, Gewicht, Schritten oder Wasser.
  Iterable<LocalDay> get _enteredDays => <String>[
    for (final day in nutritionDays.where((day) => day.entries.isNotEmpty))
      day.localDate,
    for (final checkIn in checkIns.where(
      (item) => item.weightKg > 0 || item.steps != null,
    ))
      checkIn.localDate,
    for (final item in [...dailySteps, ...water]) item.date,
  ].map(_tryParse).nonNulls;
}

/// Montag der Woche von [day].
LocalDay mondayOf(LocalDay day) => day.addDays(1 - day.weekday);

/// Neuer Rekord einer Übung in der Woche, je Art der höchste Wert.
typedef WeekReviewRecord = ({
  String exerciseId,
  String exerciseName,
  RecordKind kind,
  double value,
});

final class WeekReviewTraining {
  const WeekReviewTraining({
    required this.trainingDays,
    required this.weeklyGoal,
    required this.workouts,
    required this.sets,
    required this.volumeKg,
    required this.previousVolumeKg,
    required this.volumeChangePercent,
    required this.records,
  });

  final int trainingDays;
  final int? weeklyGoal;
  final int workouts;
  final int sets;
  final double volumeKg;
  final double previousVolumeKg;

  /// Ganze Prozent zur Vorwoche; null ohne Volumen in der Vorwoche.
  final int? volumeChangePercent;
  final List<WeekReviewRecord> records;
}

final class WeekReviewNutrition {
  const WeekReviewNutrition({
    required this.loggedDays,
    required this.averageKilocalories,
    required this.averageProteinGrams,
    required this.caloriesHitDays,
    required this.caloriesTargetDays,
    required this.proteinHitDays,
    required this.proteinTargetDays,
  });

  final int loggedDays;
  final int averageKilocalories;
  final int? averageProteinGrams;
  final int caloriesHitDays;
  final int caloriesTargetDays;
  final int proteinHitDays;
  final int proteinTargetDays;
}

/// Fortschritt des am Sonntag aktiven Ziels; [maintain] und [hasTargetDate]
/// wählen das Statuswort.
typedef WeekReviewGoalStatus = ({
  BodyGoalPace status,
  bool maintain,
  bool hasTargetDate,
  double? remainingKg,
  double? offsetFromTargetKg,
});

final class WeekReviewWeight {
  const WeekReviewWeight({
    required this.averageWeightKg,
    required this.changeKg,
    required this.weighInDays,
    required this.goal,
  });

  final double averageWeightKg;

  /// Mittel der Woche minus Mittel der Vorwoche; null, wenn eine fehlt.
  final double? changeKg;
  final int weighInDays;
  final WeekReviewGoalStatus? goal;
}

typedef WeekReviewCardio = ({
  int sessions,
  int totalMinutes,
  int targetMinutes,
});

typedef WeekReviewAverage = ({int average, int days});

/// Ob ein erfasster Tag sein Ziel traf; [noTarget], wenn er keines hat.
enum WeekReviewTargetStatus { hit, missed, noTarget }

/// Werte eines lokalen Tages der Woche; ein fehlender Wert ist null, nie 0.
/// [workouts] zählt wie `training.workouts` (0 = kein Training), [steps] ist
/// der höhere Wert aus Tagesaktivität und Check-in (0 ist ein Wert).
typedef WeekReviewDay = ({
  LocalDay date,
  int workouts,
  int? kilocalories,
  int? proteinGrams,
  WeekReviewTargetStatus? calories,
  WeekReviewTargetStatus? protein,
  int? steps,
  int? cardioMinutes,
});

/// Abgeschlossene Woche; jeder Bereich ist ohne Daten null, nie 0.
final class WeekReview {
  const WeekReview({
    required this.weekStart,
    this.training,
    this.nutrition,
    this.weight,
    this.cardio,
    this.steps,
    this.water,
    this.days = const [],
  });

  static const algorithmVersion = 'week-review-v2';

  final LocalDay weekStart;
  final WeekReviewTraining? training;
  final WeekReviewNutrition? nutrition;
  final WeekReviewWeight? weight;
  final WeekReviewCardio? cardio;
  final WeekReviewAverage? steps;
  final WeekReviewAverage? water;

  /// Sieben Tage Montag bis Sonntag, auch ohne Daten.
  final List<WeekReviewDay> days;

  LocalDay get weekEnd => weekStart.addDays(6);

  bool get hasData =>
      training != null ||
      nutrition != null ||
      weight != null ||
      cardio != null ||
      steps != null ||
      water != null;

  /// Was ein Teilen-Link der Woche zeigt; Wasser allein ergibt keine Seite
  /// (der Server meldet dann `share_link_period_empty`).
  bool get hasShareableData =>
      training != null ||
      nutrition != null ||
      weight != null ||
      cardio != null ||
      steps != null;
}

/// Wochenrückschau nach `week-review-v2`; eine reine Funktion. Der Server
/// rechnet dasselbe in `WeekReview.cs`, beide gegen
/// `contracts/fixtures/week-review.json`.
WeekReview computeWeekReview(WeekReviewInput input) {
  if (input.weekStart.weekday != DateTime.monday) {
    throw ArgumentError.value(input.weekStart, 'weekStart', 'Kein Montag.');
  }
  final training = _trainingData(input);
  final logged = _loggedDays(input);
  final steps = _valuePerDay([
    ...input.dailySteps,
    for (final checkIn in input.checkIns)
      if (checkIn.steps case final steps?)
        (date: checkIn.localDate, value: steps),
  ], input.weekStart);
  return WeekReview(
    weekStart: input.weekStart,
    training: _training(input, training),
    nutrition: _nutrition(logged),
    weight: _weight(input),
    cardio: _cardio(input),
    steps: _average(steps),
    water: _average(_valuePerDay(input.water, input.weekStart)),
    days: _days(input, training, logged, steps),
  );
}

/// Gezählte Trainings, Gewichte und Verlaufseinträge; gemeinsam für den
/// Bereich Training und die Tage.
typedef _TrainingData = ({
  List<Workout> counted,
  List<Workout> week,
  List<DailyCheckIn> checkIns,
  List<WorkoutTrendEntry> entries,
});

/// Erfasster Ernährungstag mit dem Status von Kalorien und Protein;
/// gemeinsam für den Bereich Ernährung und die Tage.
typedef _LoggedDay = ({
  NutritionDay day,
  WeekReviewTargetStatus calories,
  WeekReviewTargetStatus protein,
});

_TrainingData _trainingData(WeekReviewInput input) {
  final counted = input.workouts.where(isCountedWorkout).toList();
  final week = [
    for (final workout in counted)
      if (_inWeek(input.dayOf(workout.startedAtUtc), input.weekStart)) workout,
  ];
  if (week.isEmpty) {
    return (
      counted: counted,
      week: week,
      checkIns: const [],
      entries: const [],
    );
  }
  final checkIns = _weighed(input.checkIns);
  return (
    counted: counted,
    week: week,
    checkIns: checkIns,
    entries: workoutTrendEntries(
      counted,
      checkIns: checkIns,
      catalog: input.catalog,
      includeWarmups: false,
      dayOf: input.dayOf,
    ),
  );
}

List<WeekReviewDay> _days(
  WeekReviewInput input,
  _TrainingData training,
  List<_LoggedDay> logged,
  Map<String, int> steps,
) {
  final workouts = <String, int>{};
  for (final entry in training.entries) {
    if (!_inWeek(entry.day, input.weekStart)) continue;
    final key = entry.day.toIso();
    workouts[key] = (workouts[key] ?? 0) + 1;
  }
  final seconds = <String, int>{};
  for (final session in _weekSessions(input)) {
    final key = input.dayOf(session.startedAtUtc).toIso();
    seconds[key] = (seconds[key] ?? 0) + _seconds(session);
  }
  final nutrition = {for (final item in logged) item.day.localDate: item};
  return [
    for (var offset = 0; offset < 7; offset++)
      _day(
        input.weekStart.addDays(offset),
        workouts: workouts,
        nutrition: nutrition,
        steps: steps,
        seconds: seconds,
      ),
  ];
}

WeekReviewDay _day(
  LocalDay date, {
  required Map<String, int> workouts,
  required Map<String, _LoggedDay> nutrition,
  required Map<String, int> steps,
  required Map<String, int> seconds,
}) {
  final key = date.toIso();
  final logged = nutrition[key];
  final protein = logged?.day.totals.proteinGrams;
  return (
    date: date,
    workouts: workouts[key] ?? 0,
    kilocalories: logged == null
        ? null
        : _roundWhole(logged.day.totals.kilocalories),
    proteinGrams: protein == null ? null : _roundWhole(protein),
    calories: logged?.calories,
    protein: logged?.protein,
    steps: steps[key],
    cardioMinutes: switch (seconds[key]) {
      final value? => _minutes(value),
      null => null,
    },
  );
}

bool _inWeek(LocalDay day, LocalDay weekStart) =>
    !day.isBefore(weekStart) && !day.isAfter(weekStart.addDays(6));

bool _isoInWeek(String date, LocalDay weekStart) {
  final day = _tryParse(date);
  return day != null && _inWeek(day, weekStart);
}

LocalDay? _tryParse(String date) {
  try {
    return LocalDay.parse(date);
  } on FormatException {
    return null;
  }
}

/// Ganze Zahl, Hälfte weg von null; die Toleranz fängt Gleitkommareste wie
/// 2,4999999 bei genau einer Hälfte ab.
int _roundWhole(double value) => (value + (value < 0 ? -1e-9 : 1e-9)).round();

List<DailyCheckIn> _weighed(List<DailyCheckIn> checkIns) => [
  for (final checkIn in checkIns)
    if (checkIn.weightKg > 0) checkIn,
];

WeekReviewTraining? _training(WeekReviewInput input, _TrainingData training) {
  final start = input.weekStart;
  if (training.week.isEmpty) return null;

  final entries = training.entries;
  final thisWeek = [
    for (final entry in entries)
      if (_inWeek(entry.day, start)) entry,
  ];
  final volume = _volume(thisWeek);
  final previous = _volume([
    for (final entry in entries)
      if (_inWeek(entry.day, start.addDays(-7))) entry,
  ]);
  return WeekReviewTraining(
    trainingDays: {for (final entry in thisWeek) entry.day}.length,
    weeklyGoal: input.weeklyGoal,
    workouts: thisWeek.length,
    sets: thisWeek.fold(0, (sum, entry) => sum + entry.setCount),
    volumeKg: volume,
    previousVolumeKg: previous,
    volumeChangePercent: previous == 0
        ? null
        : _roundWhole((volume - previous) * 100 / previous),
    records: _records(
      input,
      training.counted,
      training.week,
      training.checkIns,
    ),
  );
}

double _volume(List<WorkoutTrendEntry> entries) =>
    entries.fold<double>(0, (sum, entry) => sum + entry.volumeKg);

/// Rekordereignisse der Woche mit früherem Wert derselben Art, je Übung und
/// Art der höchste; nach Name (ordinal), dann Art.
List<WeekReviewRecord> _records(
  WeekReviewInput input,
  List<Workout> counted,
  List<Workout> week,
  List<DailyCheckIn> checkIns,
) {
  final weekIds = {for (final workout in week) workout.workoutId};
  final history = exerciseRecords(
    counted,
    checkIns: checkIns,
    catalog: input.catalog,
    localDayOf: (utc) => input.dayOf(utc).toIso(),
  );
  final names = _exerciseNames(input.catalog, week);
  final records = <WeekReviewRecord>[];
  for (final exerciseId in names.keys) {
    final exercise = history[exerciseId];
    if (exercise == null) continue;
    for (final kind in RecordKind.values) {
      final best = _bestNewValue(exercise.eventsOf(kind), weekIds);
      if (best == null) continue;
      records.add((
        exerciseId: exerciseId,
        exerciseName: names[exerciseId]!,
        kind: kind,
        value: best,
      ));
    }
  }
  return records..sort((a, b) {
    final byName = a.exerciseName.compareTo(b.exerciseName);
    return byName != 0 ? byName : a.kind.index.compareTo(b.kind.index);
  });
}

/// Höchster Wert der Woche unter den Ereignissen nach dem ersten.
double? _bestNewValue(List<RecordEvent> events, Set<String> weekIds) {
  double? best;
  for (final event in events.skip(1)) {
    if (!weekIds.contains(event.workoutId)) continue;
    if (best == null || event.value > best) best = event.value;
  }
  return best;
}

/// Übungen der Woche mit Katalogname, sonst dem jüngsten Namen im Training.
Map<String, String> _exerciseNames(
  List<CatalogExercise> catalog,
  List<Workout> week,
) {
  final byId = catalogIndex(catalog);
  final names = <String, String>{};
  final ordered = [...week]
    ..sort((a, b) => a.startedAtUtc.compareTo(b.startedAtUtc));
  for (final workout in ordered) {
    for (final block in workout.exercises) {
      final id = block.sourceExerciseId;
      names[id] = byId[id]?.name ?? block.exerciseNameSnapshot;
    }
  }
  return names;
}

/// Erfasste Tage der Woche (je Datum der letzte Stand) mit dem Status von
/// Kalorien und Protein.
List<_LoggedDay> _loggedDays(WeekReviewInput input) {
  final byDate = <String, NutritionDay>{
    for (final day in input.nutritionDays)
      if (_isoInWeek(day.localDate, input.weekStart)) day.localDate: day,
  };
  final projection =
      input.projection ??
      TrainingScheduleProjection(
        schedule: null,
        plans: const [],
        workouts: const [],
        today: input.weekStart,
      );
  return [
    for (final day in byDate.values)
      if (day.entries.isNotEmpty)
        _loggedDay(
          day,
          dayTarget(
            localDate: day.localDate,
            targets: input.nutritionTargets,
            manualKind: day.dayKind,
            projection: projection,
            activity: input.activity,
          )?.target,
        ),
  ];
}

_LoggedDay _loggedDay(NutritionDay day, NutritionDayTarget? target) {
  if (target == null) {
    return (
      day: day,
      calories: WeekReviewTargetStatus.noTarget,
      protein: WeekReviewTargetStatus.noTarget,
    );
  }
  return (
    day: day,
    calories: _status(_caloriesHit(day, target)),
    protein: target.proteinGrams > 0
        ? _status(_proteinHit(day.totals.proteinGrams, target.proteinGrams))
        : WeekReviewTargetStatus.noTarget,
  );
}

WeekReviewTargetStatus _status(bool hit) =>
    hit ? WeekReviewTargetStatus.hit : WeekReviewTargetStatus.missed;

WeekReviewNutrition? _nutrition(List<_LoggedDay> logged) {
  if (logged.isEmpty) return null;
  int count(bool Function(_LoggedDay item) test) => logged.where(test).length;
  final proteins = [for (final item in logged) ?item.day.totals.proteinGrams];
  return WeekReviewNutrition(
    loggedDays: logged.length,
    averageKilocalories: _roundWhole(
      _sum([for (final item in logged) item.day.totals.kilocalories]) /
          logged.length,
    ),
    averageProteinGrams: proteins.isEmpty
        ? null
        : _roundWhole(_sum(proteins) / proteins.length),
    caloriesHitDays: count(
      (item) => item.calories == WeekReviewTargetStatus.hit,
    ),
    caloriesTargetDays: count(
      (item) => item.calories != WeekReviewTargetStatus.noTarget,
    ),
    proteinHitDays: count((item) => item.protein == WeekReviewTargetStatus.hit),
    proteinTargetDays: count(
      (item) => item.protein != WeekReviewTargetStatus.noTarget,
    ),
  );
}

double _sum(List<double> values) => values.fold(0, (sum, value) => sum + value);

/// ±10 % inklusive, mit der Toleranz des Ernährungsdurchschnitts.
bool _caloriesHit(NutritionDay day, NutritionDayTarget target) =>
    NutritionAverageDay(
      localDate: day.localDate,
      kilocalories: day.totals.kilocalories,
      targetKilocalories: target.kilocalories,
    ).isWithinTarget;

/// Ab 90 % des Ziels inklusive; fehlendes Protein ist nicht getroffen.
bool _proteinHit(double? protein, double target) =>
    protein != null && protein >= target * 0.9 - 1e-9;

WeekReviewWeight? _weight(WeekReviewInput input) {
  final weights = <BodyGoalWeight>[
    for (final checkIn in _weighed(input.checkIns))
      (date: checkIn.localDate, weightKg: checkIn.weightKg),
  ];
  final week = _dayMaxima(weights, input.weekStart);
  if (week.isEmpty) return null;

  final previous = _dayMaxima(weights, input.weekStart.addDays(-7));
  final average = _sum(week) / week.length;
  return WeekReviewWeight(
    averageWeightKg: average,
    changeKg: previous.isEmpty
        ? null
        : average - _sum(previous) / previous.length,
    weighInDays: week.length,
    goal: _goalStatus(input, weights),
  );
}

/// Höchstes Gewicht je Tag der Woche ab [weekStart].
List<double> _dayMaxima(List<BodyGoalWeight> weights, LocalDay weekStart) {
  final byDay = <String, double>{};
  for (final weight in weights) {
    if (!_isoInWeek(weight.date, weekStart)) continue;
    final kept = byDay[weight.date];
    if (kept == null || weight.weightKg > kept) {
      byDay[weight.date] = weight.weightKg;
    }
  }
  return byDay.values.toList();
}

/// Ziel-Fortschritt am Sonntag mit dem dann aktiven Ziel (das zuletzt
/// begonnene); null ohne solches Ziel.
WeekReviewGoalStatus? _goalStatus(
  WeekReviewInput input,
  List<BodyGoalWeight> weights,
) {
  final sunday = input.weekStart.addDays(6).toIso();
  WeekReviewGoal? active;
  for (final item in input.bodyGoals) {
    final ended = item.endedOn;
    final activeOnSunday =
        item.goal.startDate.compareTo(sunday) <= 0 &&
        (ended == null || ended.compareTo(sunday) > 0);
    if (activeOnSunday &&
        (active == null ||
            item.goal.startDate.compareTo(active.goal.startDate) >= 0)) {
      active = item;
    }
  }
  if (active == null) return null;
  final goal = active.goal;
  final progress = BodyGoalProgress.evaluate(
    goal: goal,
    weights: weights,
    today: sunday,
  );
  if (progress == null) return null;
  return (
    status: progress.status,
    maintain:
        goal.kind == BodyGoalKind.maintain ||
        goal.startWeightKg == goal.targetWeightKg,
    hasTargetDate: goal.targetDate != null,
    remainingKg: progress.remainingKg,
    offsetFromTargetKg: progress.offsetFromTargetKg,
  );
}

/// Nicht gelöschte Cardio-Einheiten mit lokalem Starttag in der Woche.
List<WeekReviewCardioSession> _weekSessions(WeekReviewInput input) => [
  for (final session in input.cardioSessions)
    if (!session.deleted &&
        _inWeek(input.dayOf(session.startedAtUtc), input.weekStart))
      session,
];

/// Aktive Dauer in ganzen Sekunden: Ende minus Start abzüglich der Pausen.
int _seconds(WeekReviewCardioSession session) =>
    (session.endedAtUtc.difference(session.startedAtUtc) - session.paused)
        .inSeconds;

WeekReviewCardio? _cardio(WeekReviewInput input) {
  final sessions = _weekSessions(input);
  if (sessions.isEmpty) return null;
  final seconds = sessions.fold(0, (sum, item) => sum + _seconds(item));
  final inZone = sessions.fold(
    0,
    (sum, item) => sum + item.timeInZone.inSeconds,
  );
  return (
    sessions: sessions.length,
    totalMinutes: _minutes(seconds),
    targetMinutes: _minutes(inZone),
  );
}

/// Ganze Minuten, eine halbe rundet auf (wie die Cardio-Statistik).
int _minutes(int seconds) => (seconds + 30) ~/ 60;

/// Höchster Wert je Tag der Woche ab [start]; 0 ist ein Wert.
Map<String, int> _valuePerDay(List<WeekReviewDayValue> values, LocalDay start) {
  final byDay = <String, int>{};
  for (final item in values) {
    if (!_isoInWeek(item.date, start)) continue;
    final kept = byDay[item.date];
    if (kept == null || item.value > kept) byDay[item.date] = item.value;
  }
  return byDay;
}

/// Ø über die Tage mit Wert.
WeekReviewAverage? _average(Map<String, int> byDay) {
  if (byDay.isEmpty) return null;
  final total = byDay.values.fold(0, (sum, value) => sum + value);
  return (average: _roundWhole(total / byDay.length), days: byDay.length);
}

// Sätze

const _minus = '−';

/// 1 kg in lb für die Sätze, wie der Server (`WeekReviewText.ToUnit`).
const weekReviewPoundsPerKilogram = 2.2046226218;

/// Bis zu drei Sätze: Training, Ernährung, Gewicht; ein Satz ohne Inhalt
/// entfällt. Gleiche Texte wie `WeekReviewText` auf dem Server.
List<String> weekReviewSummary(WeekReview review, WeightUnit unit) => [
  if (review.training case final training?) _trainingSentence(training),
  if (review.nutrition case final nutrition?) _nutritionSentence(nutrition),
  if (review.weight case final weight?) ?_weightSentence(weight, unit),
];

String _trainingSentence(WeekReviewTraining training) {
  final n = training.trainingDays;
  final days = switch (training.weeklyGoal) {
    final goal? =>
      '$n von $goal ${goal == 1 ? 'Trainingstag' : 'Trainingstagen'}',
    null => '$n ${n == 1 ? 'Trainingstag' : 'Trainingstage'}',
  };
  final volume = switch (training.volumeChangePercent) {
    null => '',
    0 => ', Volumen wie Vorwoche',
    final up when up > 0 => ', Volumen +$up %',
    final down => ', Volumen $_minus${-down} %',
  };
  final records = switch (training.records.length) {
    0 => '',
    1 => ', 1 neuer Rekord',
    final count => ', $count neue Rekorde',
  };
  return '$days$volume$records.';
}

String _nutritionSentence(WeekReviewNutrition nutrition) {
  final calories = nutrition.caloriesTargetDays > 0
      ? 'Kalorienziel an ${nutrition.caloriesHitDays} von '
            '${nutrition.caloriesTargetDays} Tagen'
      : '${nutrition.loggedDays} von 7 Tagen erfasst';
  final protein = nutrition.proteinTargetDays > 0
      ? ', Protein an ${nutrition.proteinHitDays} von '
            '${nutrition.proteinTargetDays}'
      : '';
  return '$calories$protein.';
}

String? _weightSentence(WeekReviewWeight weight, WeightUnit unit) {
  final word = switch (weight.goal) {
    final goal? => weekReviewStatusWord(goal),
    null => null,
  };
  final change = weight.changeKg;
  if (change == null) return word == null ? null : 'Körperziel: $word.';
  final shown = weekReviewWeightChange(change, unit);
  final sign = change > 0 ? '+' : _minus;
  final difference = shown == 0
      ? 'Gewicht unverändert zur Vorwoche'
      : 'Gewicht $sign${_decimal(shown)} '
            '${weekReviewUnitLabel(unit)} zur Vorwoche';
  return word == null ? '$difference.' : '$difference, $word.';
}

/// Betrag einer Gewichtsänderung in der Kontoeinheit auf 0,1 gerundet
/// (Hälfte weg von null).
double weekReviewWeightChange(double changeKg, WeightUnit unit) {
  final value = unit == WeightUnit.lbs
      ? changeKg * weekReviewPoundsPerKilogram
      : changeKg;
  return _roundWhole(value.abs() * 10) / 10;
}

/// Einheit in den Sätzen, wie die Fixture: „kg“ oder „lb“.
String weekReviewUnitLabel(WeightUnit unit) =>
    unit == WeightUnit.lbs ? 'lbs' : 'kg';

/// Zahl mit Dezimalkomma, ohne Tausenderpunkt und ohne Nachkommanull.
String _decimal(double value) {
  final text = value.toStringAsFixed(1);
  return (text.endsWith('.0') ? text.substring(0, text.length - 2) : text)
      .replaceFirst('.', ',');
}

/// Wort der Ziel-Anzeige (`body_goal_progress_view.dart`).
String weekReviewStatusWord(WeekReviewGoalStatus goal) => switch (goal.status) {
  BodyGoalPace.onTrack => goal.maintain ? 'stabil' : 'auf Kurs',
  BodyGoalPace.tooSlow => goal.hasTargetDate ? 'zu langsam' : 'kaum Bewegung',
  BodyGoalPace.wrongDirection =>
    goal.maintain ? 'entfernt sich' : 'falsche Richtung',
  BodyGoalPace.reached => 'Ziel erreicht',
  BodyGoalPace.insufficientData => 'zu wenig Messungen',
};
