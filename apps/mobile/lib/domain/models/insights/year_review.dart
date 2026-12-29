import 'dart:math' as math;

import '../body/body_tracking.dart';
import '../cardio/cardio_session.dart';
import '../training/cardio_plan_completion.dart';
import '../training/exercise_catalog_model.dart';
import '../training/muscle_volume.dart';
import '../training/muscles.dart';
import '../training/strength_active_time.dart';
import '../training/training_schedule.dart';
import '../training/training_statistics.dart';
import '../training/week_streak.dart';
import '../training/workout_model.dart';
import '../training/workout_rules.dart';

/// So viele Trainingstage braucht ein Jahr für den Rückblick.
const minYearReviewDays = 5;

const _kgPerTonne = 1000;
const _minVolumeKg = 6000.0;
const _minStrengthWorkouts = 5;
const _minTimeSeconds = 5 * _secondsPerHour;
const _secondsPerHour = 3600;
const _hoursPerDay = 24;
const _minOrderPairs = 10;
const _minMuscleSets = 10;
const _minComparedWorkouts = 3;
const _minComparedDays = 14;
const _maxWeightRows = 5;
const _minMoreRepetitions = 2;
const _maxStacks = 8;
const _maxSpecialDays = 3;
const _minCheckIns = 6;
const _minCheckInDays = 28;
const _averagedCheckIns = 3;
const _minWeightChangeTenths = 5;
const _maxClosingFigures = 4;

/// Letztes abgeschlossenes Kalenderjahr am lokalen Tag [today].
int yearReviewYearOf(LocalDay today) => today.year - 1;

/// Eingaben des Rückblicks auf [year]. [workouts], [cardioSessions] und
/// [checkIns] dürfen andere Jahre und Gelöschtes enthalten.
class YearReviewInput {
  const YearReviewInput({
    required this.year,
    this.workouts = const [],
    this.cardioSessions = const [],
    this.checkIns = const [],
    this.catalog = const [],
    this.schedule,
    this.includeWarmups = false,
  });

  final int year;
  final List<Workout> workouts;
  final List<CardioSession> cardioSessions;
  final List<DailyCheckIn> checkIns;
  final List<CatalogExercise> catalog;

  /// Heutiger Rhythmus; frühere sind nicht gespeichert.
  final TrainingSchedule? schedule;

  /// Schalter „Aufwärmsätze einbeziehen“ der Statistik.
  final bool includeWarmups;

  YearReviewInput withWorkouts(List<Workout> workouts) => YearReviewInput(
    year: year,
    workouts: workouts,
    cardioSessions: cardioSessions,
    checkIns: checkIns,
    catalog: catalog,
    schedule: schedule,
    includeWarmups: includeWarmups,
  );
}

/// Rückblick mit seinen Karten in Anzeigereihenfolge; leer unter
/// [minYearReviewDays] Trainingstagen.
class YearReview {
  const YearReview({
    required this.year,
    required this.trainingDays,
    required this.cards,
  });

  final int year;
  final int trainingDays;
  final List<YearReviewCard> cards;

  bool get hasEnoughData => cards.isNotEmpty;
}

sealed class YearReviewCard {
  const YearReviewCard();
}

/// Ein Strahl je Trainingstag.
class YearRay {
  const YearRay({
    required this.day,
    required this.turn,
    required this.length,
    required this.strengthShare,
  });

  final LocalDay day;

  /// Lage im Kreis von 0 bis unter 1.
  final double turn;

  /// Länge von 0,25 bis 1.
  final double length;

  /// Anteil der Kraftminuten, 0 bis 1.
  final double strengthShare;
}

/// Karte 1: alle Trainingstage im Kreis.
class YearDaysCard extends YearReviewCard {
  const YearDaysCard({required this.rays});

  final List<YearRay> rays;

  LocalDay get firstDay => rays.first.day;
}

/// Vergleichsobjekte der Schätzkarte mit ihrer Masse in Tonnen.
enum YearVolumeObject {
  elephant(6),
  blueWhale(130),
  spaceStation(420),
  eiffelTower(7300);

  const YearVolumeObject(this.tonnes);

  final int tonnes;
}

/// Karte 2: bewegtes Volumen als Schätzfrage. Tonnen stehen in ganzen
/// Zehnteln, damit Anzeige und Abweichung zusammenpassen.
class YearVolumeCard extends YearReviewCard {
  const YearVolumeCard({
    required this.volumeKg,
    this.bodyweightMissing = false,
  });

  final double volumeKg;

  /// Ob ohne Check-in Körpergewicht in der Summe fehlt.
  final bool bodyweightMissing;

  static const _limits = [16, 80, 160, 400, 800, 1600, 4000, 8000, 16000];
  static const _steps = 160;

  double get tonnes => volumeKg / _kgPerTonne;

  /// Angezeigtes Volumen: unter 100 t mit einer Nachkommastelle, sonst ganz.
  int get shownTenths =>
      tonnes < 100 ? (volumeKg / 100).round() : tonnes.round() * 10;

  int get _limit =>
      _limits.firstWhere((l) => l >= 1.5 * tonnes, orElse: () => _limits.last);

  int get stepTenths => _limit * 10 ~/ _steps;
  int get minTenths => 2 * stepTenths;
  int get maxTenths => _limit * 10;
  int get startTenths => maxTenths ~/ 2;

  /// Größtes Objekt, dessen Masse zu mindestens 95 % erreicht ist.
  YearVolumeObject get object => YearVolumeObject.values.lastWhere(
    (object) => tonnes >= 0.95 * object.tonnes,
    orElse: () => YearVolumeObject.elephant,
  );

  double get ratio => tonnes / object.tonnes;
}

/// Karte 3: Zeit im Training.
class YearTimeCard extends YearReviewCard {
  const YearTimeCard({
    required this.totalSeconds,
    required this.cardioSeconds,
    required this.typicalStrengthMinutes,
  });

  final double totalSeconds;
  final double cardioSeconds;

  /// Median der Krafttrainings; null ohne Krafttraining.
  final int? typicalStrengthMinutes;

  int get hours => totalSeconds ~/ _secondsPerHour;
  int get fullDays => hours ~/ _hoursPerDay;
  int get remainingHours => hours % _hoursPerDay;
}

/// Karte 4: Pläne in ihrer Reihenfolge.
class YearOrderCard extends YearReviewCard {
  const YearOrderCard({
    required this.matching,
    required this.pairs,
    required this.planCount,
    required this.firstSlot,
    required this.cells,
  });

  final int matching;
  final int pairs;

  /// Slots der Reihenfolge, also Felder je Durchgang.
  final int planCount;

  /// Slot der ersten Einheit; davor bleibt der erste Durchgang leer.
  final int firstSlot;

  /// Felder fortlaufend ab [firstSlot]: true für eine Einheit, false für
  /// einen übersprungenen Plan.
  final List<bool> cells;
}

typedef YearMuscle = ({Muscle muscle, double sets});

/// Karte 5: die stärksten Muskeln, absteigend, höchstens drei.
class YearMusclesCard extends YearReviewCard {
  const YearMusclesCard({required this.top});

  final List<YearMuscle> top;
}

typedef YearWeightGain = ({
  String exerciseId,
  String name,
  double fromKg,
  double toKg,
});

/// Karte 6: Übungen mit mehr Gewicht im schwersten Satz.
class YearWeightsCard extends YearReviewCard {
  const YearWeightsCard({required this.exerciseCount, required this.rows});

  final int exerciseCount;
  final List<YearWeightGain> rows;
}

/// Karte 7: mehr Wiederholungen mit demselben Gewicht.
class YearExerciseCard extends YearReviewCard {
  const YearExerciseCard({
    required this.name,
    required this.weightKg,
    required this.repetitions,
  });

  final String name;
  final double weightKg;

  /// Bester Satz je gezeigtem Training, vom ersten zum letzten.
  final List<int> repetitions;
}

/// Ein besonderer Tag mit seiner längsten Einheit: [sets] bei Krafttraining,
/// sonst [cardioMinutes].
typedef YearSpecialDay = ({
  LocalDay day,
  String title,
  int? sets,
  int? cardioMinutes,
});

/// Karte 8: Weihnachten oder andere besondere Tage, höchstens drei.
class YearSpecialDaysCard extends YearReviewCard {
  const YearSpecialDaysCard({required this.christmas, required this.days});

  final bool christmas;
  final List<YearSpecialDay> days;
}

/// Karte 9: Verlauf des Körpergewichts; kommt nie aufs geteilte Bild.
class YearBodyweightCard extends YearReviewCard {
  const YearBodyweightCard({required this.changeKg, required this.points});

  /// Durchschnitt der letzten drei minus der ersten drei Check-ins, auf eine
  /// Nachkommastelle gerundet.
  final double changeKg;
  final List<({LocalDay day, double weightKg})> points;
}

enum YearFigureKind {
  tonnes,
  hours,
  weeksInARow,
  order,
  trainingDays,
  sets,
  cardioHours,
}

/// Eine Zahl der Abschlusskarte. [value] sind bei [YearFigureKind.tonnes]
/// Zehntel, [total] gibt es nur bei [YearFigureKind.order].
typedef YearFigure = ({YearFigureKind kind, int value, int? total});

/// Karte 10: Abschluss mit den Zahlen des geteilten Bildes.
class YearClosingCard extends YearReviewCard {
  const YearClosingCard({required this.rays, required this.figures});

  final List<YearRay> rays;
  final List<YearFigure> figures;
}

/// Lokale Tage in [year] mit beendetem Krafttraining oder Cardio.
Set<LocalDay> yearTrainingDays(
  int year, {
  required Iterable<Workout> workouts,
  required Iterable<CardioSession> cardioSessions,
}) => {
  for (final workout in workouts)
    if (isCountedWorkout(workout)) localDayOfUtc(workout.startedAtUtc),
  for (final session in cardioSessions)
    if (session.deletedAtUtc == null) localDayOfUtc(session.startedAtUtc),
}..removeWhere((day) => day.year != year);

/// Berechnet den Rückblick und welche Karten erscheinen.
YearReview computeYearReview(YearReviewInput input) {
  final data = _YearData(input);
  if (data.minutes.length < minYearReviewDays) {
    return YearReview(
      year: input.year,
      trainingDays: data.minutes.length,
      cards: const [],
    );
  }
  final rays = _raysOf(data.minutes);
  final volume = _volumeCard(data);
  final time = _timeCard(data);
  final order = _orderCard(data);
  final weights = _weightsCard(data);
  return YearReview(
    year: input.year,
    trainingDays: data.minutes.length,
    cards: [
      YearDaysCard(rays: rays),
      ?volume,
      ?time,
      ?order,
      ?_musclesCard(data),
      ?weights,
      ?_exerciseCard(data, {
        for (final row in weights?.rows ?? const <YearWeightGain>[])
          row.exerciseId,
      }),
      ?_specialDaysCard(data),
      ?_bodyweightCard(input),
      YearClosingCard(
        rays: rays,
        figures: _figures(data, volume: volume, time: time, order: order),
      ),
    ],
  );
}

typedef _DayMinutes = ({double strength, double cardio});

/// Trainings und Einheiten des Jahres mit einmal berechneten Dauern.
class _YearData {
  _YearData(this.input) {
    final sessions = [
      for (final session in input.cardioSessions)
        if (session.deletedAtUtc == null) session,
    ];
    final periods = <CardioPeriod>[
      for (final session in sessions)
        (
          startedAtUtc: session.startedAtUtc,
          endedAtUtc: session.endedAtUtc,
          pauses: session.pauses,
        ),
    ];
    final catalogById = catalogIndex(input.catalog);
    for (final workout in _countedOf(input)) {
      strength.add((
        workout: workout,
        day: localDayOfUtc(workout.startedAtUtc),
        seconds: strengthActiveSeconds(
          workout.startedAtUtc,
          workout.endedAtUtc!,
          periods.where(
            (period) =>
                period.endedAtUtc.isAfter(workout.startedAtUtc) &&
                period.startedAtUtc.isBefore(workout.endedAtUtc!),
          ),
        ),
        stats: blockStatsOf(
          workout,
          bodyweightKg: bodyweightForWorkout(workout, input.checkIns),
          catalogById: catalogById,
          includeWarmups: input.includeWarmups,
        ),
      ));
    }
    for (final session in sessions) {
      final day = localDayOfUtc(session.startedAtUtc);
      if (day.year == input.year) cardio.add((session: session, day: day));
    }
    _collectMinutes();
  }

  final YearReviewInput input;

  /// Chronologisch, bei gleichem Beginn nach ID.
  final strength = <_StrengthUnit>[];
  final cardio = <({CardioSession session, LocalDay day})>[];

  /// Minuten je Trainingstag.
  final minutes = <LocalDay, _DayMinutes>{};

  static List<Workout> _countedOf(YearReviewInput input) =>
      input.workouts
          .where(
            (workout) =>
                isCountedWorkout(workout) &&
                localDayOfUtc(workout.startedAtUtc).year == input.year,
          )
          .toList()
        ..sort((a, b) {
          final byStart = a.startedAtUtc.compareTo(b.startedAtUtc);
          return byStart != 0 ? byStart : a.workoutId.compareTo(b.workoutId);
        });

  void _collectMinutes() {
    void add(LocalDay day, {double strength = 0, double cardio = 0}) {
      final before = minutes[day] ?? (strength: 0.0, cardio: 0.0);
      minutes[day] = (
        strength: before.strength + strength,
        cardio: before.cardio + cardio,
      );
    }

    for (final unit in strength) {
      add(unit.day, strength: unit.seconds / 60);
    }
    for (final unit in cardio) {
      add(unit.day, cardio: _secondsOf(unit.session) / 60);
    }
  }

  int get setCount => strength.fold(0, (sum, unit) => sum + unit.setCount);

  double get cardioSeconds =>
      _exactSum([for (final unit in cardio) _secondsOf(unit.session)]);
}

typedef _StrengthUnit = ({
  Workout workout,
  LocalDay day,
  double seconds,
  List<ExerciseStats> stats,
});

extension on _StrengthUnit {
  int get setCount => stats.fold(0, (sum, stat) => sum + stat.setCount);
}

/// Summe ohne angesammelten Rechenrest, erst am Ende auf die achte
/// Nachkommastelle gerundet (Genauigkeit von [compareStatisticsValues]). Einfach
/// addiert läge eine Summe von genau 5 Stunden oder 6050 kg knapp unter der
/// Grenze und fiele zu klein aus. Je Wert zu runden genügt nicht: Umgerechnete
/// Pfund haben mehr Nachkommastellen.
double _exactSum(Iterable<double> values) {
  // Neumaier: [lost] sammelt, was beim Addieren an Stellen verloren geht.
  var sum = 0.0;
  var lost = 0.0;
  for (final value in values) {
    final next = sum + value;
    lost += sum.abs() >= value.abs()
        ? (sum - next) + value
        : (value - next) + sum;
    sum = next;
  }
  return ((sum + lost) * _unitsPerOne).roundToDouble() / _unitsPerOne;
}

const _unitsPerOne = 100000000;

double _secondsOf(CardioSession session) =>
    session.duration.inMicroseconds / Duration.microsecondsPerSecond;

List<YearRay> _raysOf(Map<LocalDay, _DayMinutes> minutes) {
  final days = minutes.keys.toList()..sort();
  double totalOf(LocalDay day) => minutes[day]!.strength + minutes[day]!.cardio;
  final sorted = [for (final day in days) totalOf(day)]..sort();
  final longest = sorted[(0.95 * sorted.length).ceil() - 1];
  final span = days.first.daysUntil(days.last) + 1;
  return [
    for (final day in days)
      YearRay(
        day: day,
        turn: days.first.daysUntil(day) / span,
        length: longest <= 0
            ? 0.25
            : 0.25 + 0.75 * math.min(1, totalOf(day) / longest),
        strengthShare: totalOf(day) <= 0
            ? 1
            : minutes[day]!.strength / totalOf(day),
      ),
  ];
}

YearVolumeCard? _volumeCard(_YearData data) {
  if (data.strength.length < _minStrengthWorkouts) return null;
  final volume = _exactSum([
    for (final unit in data.strength)
      for (final stat in unit.stats)
        for (final set in stat.sets) set.volumeKg,
  ]);
  return compareStatisticsValues(volume, _minVolumeKg) < 0
      ? null
      : YearVolumeCard(
          volumeKg: volume,
          bodyweightMissing: data.strength.any(
            (unit) => unit.stats.any((stat) => stat.bodyweightMissing),
          ),
        );
}

YearTimeCard? _timeCard(_YearData data) {
  final strength = [for (final unit in data.strength) unit.seconds]..sort();
  final cardio = data.cardioSeconds;
  final total = _exactSum([cardio, ...strength]);
  if (total < _minTimeSeconds) return null;
  return YearTimeCard(
    totalSeconds: total,
    cardioSeconds: cardio,
    typicalStrengthMinutes: strength.isEmpty
        ? null
        : (_median(strength) / 60).round(),
  );
}

double _median(List<double> sorted) {
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle]) / 2;
}

YearOrderCard? _orderCard(_YearData data) {
  final schedule = data.input.schedule;
  if (schedule == null || !schedule.isSequence) return null;
  final plans = [for (final slot in schedule.slots) ?slot.planId];
  if (plans.toSet().length < 2) return null;
  final slots = _completedSlots(data, plans);
  final pairs = slots.length - 1;
  if (pairs < _minOrderPairs) return null;
  var matching = 0;
  final cells = [true];
  for (var i = 1; i < slots.length; i++) {
    final skipped = (slots[i] - slots[i - 1] - 1) % plans.length;
    if (skipped == 0) matching++;
    cells
      ..addAll(List.filled(skipped, false))
      ..add(true);
  }
  if (matching * 5 < pairs * 4) return null;
  return YearOrderCard(
    matching: matching,
    pairs: pairs,
    planCount: plans.length,
    firstSlot: slots.first,
    cells: cells,
  );
}

/// Slots der Abschlüsse aus [plans] im Jahr, nach Ende, dann ID.
List<int> _completedSlots(_YearData data, List<String> plans) {
  final completions =
      [
        for (final unit in data.strength)
          (
            id: unit.workout.workoutId,
            slot: plans.indexOf(unit.workout.sourcePlanId ?? ''),
            end: unit.workout.endedAtUtc!,
          ),
        for (final completion in cardioCompletionsOf([
          for (final unit in data.cardio) unit.session,
        ]))
          (
            id: completion.sessionId,
            slot: plans.indexOf(completion.planId),
            end: completion.endedAtUtc,
          ),
      ].where((completion) => completion.slot >= 0).toList()..sort((a, b) {
        final byEnd = a.end.compareTo(b.end);
        return byEnd != 0 ? byEnd : a.id.compareTo(b.id);
      });
  return [for (final completion in completions) completion.slot];
}

YearMusclesCard? _musclesCard(_YearData data) {
  if (data.strength.isEmpty) return null;
  final volume = MuscleVolume.fromWorkouts(
    [for (final unit in data.strength) unit.workout],
    catalogIndex(data.input.catalog),
    fromUtc: data.strength.first.workout.startedAtUtc,
    toUtc: data.strength.last.workout.startedAtUtc.add(
      const Duration(microseconds: 1),
    ),
  );
  final top = [
    for (final muscle in volume.ranked.take(3))
      if (volume.setsFor(muscle) case final sets when sets > 0)
        (muscle: muscle, sets: sets),
  ];
  if (top.isEmpty || top.first.sets < _minMuscleSets) return null;
  if (top.length > 1 && top[1].sets == top.first.sets) return null;
  return YearMusclesCard(top: top);
}

/// Erfasste Arbeitssätze einer Übung je Training, chronologisch.
class _ExerciseYear {
  _ExerciseYear(this.exerciseId, this.kind);

  final String exerciseId;
  final ExerciseKind kind;

  /// Name aus dem jüngsten Training.
  String name = '';
  final trainings = <({LocalDay day, List<LoggedSet> sets})>[];
}

List<_ExerciseYear> _exerciseYears(_YearData data, Set<ExerciseKind> kinds) {
  final result = <(String, ExerciseKind), _ExerciseYear>{};
  for (final unit in data.strength) {
    final inWorkout = <(String, ExerciseKind), List<LoggedSet>>{};
    for (final block in unit.workout.exercises) {
      final kind = block.exerciseTypeSnapshot;
      if (!kinds.contains(kind)) continue;
      final sets = block.sets.where(
        (set) => set.setType != SetType.warmup && isSetRecorded(set, kind),
      );
      if (sets.isEmpty) continue;
      final key = (block.sourceExerciseId, kind);
      (inWorkout[key] ??= []).addAll(sets);
      (result[key] ??= _ExerciseYear(block.sourceExerciseId, kind)).name =
          block.exerciseNameSnapshot;
    }
    for (final MapEntry(:key, value: sets) in inWorkout.entries) {
      result[key]!.trainings.add((day: unit.day, sets: sets));
    }
  }
  return result.values.toList();
}

YearWeightsCard? _weightsCard(_YearData data) {
  final gains = [
    for (final exercise in _exerciseYears(data, const {
      ExerciseKind.strength,
      ExerciseKind.bodyweightLoaded,
    }))
      ?_weightGain(exercise),
  ];
  if (gains.length < 2) return null;
  gains.sort((a, b) {
    final byGain = compareStatisticsValues(
      b.toKg / b.fromKg,
      a.toKg / a.fromKg,
    );
    return byGain != 0 ? byGain : a.name.compareTo(b.name);
  });
  return YearWeightsCard(
    exerciseCount: gains.length,
    rows: gains.take(_maxWeightRows).toList(),
  );
}

YearWeightGain? _weightGain(_ExerciseYear exercise) {
  final trainings = exercise.trainings;
  if (!_comparable([for (final training in trainings) training.day])) {
    return null;
  }
  double heaviest(List<LoggedSet> sets) =>
      sets.fold(0, (max, set) => math.max(max, set.weightKg ?? 0));
  final from = heaviest(trainings.first.sets);
  final to = heaviest(trainings.last.sets);
  if (from <= 0 || compareStatisticsValues(to, from) <= 0) return null;
  return (
    exerciseId: exercise.exerciseId,
    name: exercise.name,
    fromKg: from,
    toKg: to,
  );
}

/// Genug Trainings über genug Tage für einen Vergleich.
bool _comparable(List<LocalDay> days) =>
    days.length >= _minComparedWorkouts &&
    days.first.daysUntil(days.last) >= _minComparedDays;

typedef _RepetitionGain = ({
  String name,
  double weightKg,
  List<int> repetitions,
});

YearExerciseCard? _exerciseCard(_YearData data, Set<String> excluded) {
  final gains = [
    for (final exercise in _exerciseYears(data, const {ExerciseKind.strength}))
      if (!excluded.contains(exercise.exerciseId))
        ..._repetitionGains(exercise),
  ]..sort(_compareGains);
  if (gains.isEmpty) return null;
  final best = gains.first;
  return YearExerciseCard(
    name: best.name,
    weightKg: best.weightKg,
    repetitions: _evenly(best.repetitions, _maxStacks),
  );
}

Iterable<_RepetitionGain> _repetitionGains(_ExerciseYear exercise) sync* {
  final byWeight = <double, List<({LocalDay day, int repetitions})>>{};
  for (final training in exercise.trainings) {
    final best = <double, int>{};
    for (final set in training.sets) {
      final weight = roundToTwoDecimals(set.weightKg!);
      best[weight] = math.max(best[weight] ?? 0, set.repetitions!);
    }
    for (final MapEntry(key: weight, value: repetitions) in best.entries) {
      (byWeight[weight] ??= []).add((
        day: training.day,
        repetitions: repetitions,
      ));
    }
  }
  for (final MapEntry(key: weight, value: trainings) in byWeight.entries) {
    if (!_comparable([for (final training in trainings) training.day])) {
      continue;
    }
    final gain = trainings.last.repetitions - trainings.first.repetitions;
    if (gain < _minMoreRepetitions) continue;
    yield (
      name: exercise.name,
      weightKg: weight,
      repetitions: [for (final training in trainings) training.repetitions],
    );
  }
}

/// Größte Differenz, dann mehr Trainings, dann Name, dann höheres Gewicht.
int _compareGains(_RepetitionGain a, _RepetitionGain b) {
  int gainOf(_RepetitionGain gain) =>
      gain.repetitions.last - gain.repetitions.first;
  final byGain = gainOf(b).compareTo(gainOf(a));
  if (byGain != 0) return byGain;
  final byCount = b.repetitions.length.compareTo(a.repetitions.length);
  if (byCount != 0) return byCount;
  final byName = a.name.compareTo(b.name);
  return byName != 0 ? byName : b.weightKg.compareTo(a.weightKg);
}

/// Höchstens [count] Werte: erster, letzter und gleichmäßig verteilte.
List<int> _evenly(List<int> values, int count) => values.length <= count
    ? values
    : [
        for (var i = 0; i < count; i++)
          values[(i * (values.length - 1) / (count - 1)).round()],
      ];

const _christmas = [(12, 24), (12, 25), (12, 26)];
const _holidays = [(1, 1), (5, 1), (10, 3), (12, 31)];

YearSpecialDaysCard? _specialDaysCard(_YearData data) {
  List<YearSpecialDay> trainedOn(List<(int, int)> dates) => [
    for (final (month, day) in dates)
      if (LocalDay(data.input.year, month, day) case final date
          when data.minutes.containsKey(date))
        _specialDay(data, date),
  ];
  final christmas = trainedOn(_christmas);
  if (christmas.isNotEmpty) {
    return YearSpecialDaysCard(christmas: true, days: christmas);
  }
  final holidays = trainedOn(_holidays);
  if (holidays.isEmpty) return null;
  return YearSpecialDaysCard(
    christmas: false,
    days: holidays.sublist(math.max(0, holidays.length - _maxSpecialDays)),
  );
}

/// Längste Einheit an [day]; bei gleicher Dauer Kraft vor Cardio, dann die
/// frühere.
YearSpecialDay _specialDay(_YearData data, LocalDay day) {
  YearSpecialDay? longest;
  var seconds = -1.0;
  for (final unit in data.strength.where((unit) => unit.day == day)) {
    if (unit.seconds <= seconds) continue;
    seconds = unit.seconds;
    longest = (
      day: day,
      title: unit.workout.title,
      sets: unit.setCount,
      cardioMinutes: null,
    );
  }
  final sessions = data.cardio.where((unit) => unit.day == day).toList()
    ..sort((a, b) => a.session.startedAtUtc.compareTo(b.session.startedAtUtc));
  for (final (:session, day: _) in sessions) {
    if (_secondsOf(session) <= seconds) continue;
    seconds = _secondsOf(session);
    longest = (
      day: day,
      title: session.activityType.label,
      sets: null,
      cardioMinutes: (seconds / 60).round(),
    );
  }
  return longest!;
}

YearBodyweightCard? _bodyweightCard(YearReviewInput input) {
  final points = [
    for (final checkIn in input.checkIns)
      if (checkIn.weightKg > 0)
        if (LocalDay.parse(checkIn.localDate) case final day
            when day.year == input.year)
          (day: day, weightKg: checkIn.weightKg),
  ]..sort((a, b) => a.day.compareTo(b.day));
  if (points.length < _minCheckIns ||
      points.first.day.daysUntil(points.last.day) < _minCheckInDays) {
    return null;
  }
  // In ganzen Hundertsteln, damit ein exaktes x,x5 aufgerundet wird.
  int hundredths(Iterable<({LocalDay day, double weightKg})> values) =>
      values.fold(0, (sum, point) => sum + (point.weightKg * 100).round());
  final change =
      hundredths(points.skip(points.length - _averagedCheckIns)) -
      hundredths(points.take(_averagedCheckIns));
  const perTenth = 10 * _averagedCheckIns;
  final tenths = (change.abs() + perTenth ~/ 2) ~/ perTenth;
  if (tenths < _minWeightChangeTenths) return null;
  return YearBodyweightCard(
    changeKg: change.sign * tenths / 10,
    points: points,
  );
}

List<YearFigure> _figures(
  _YearData data, {
  required YearVolumeCard? volume,
  required YearTimeCard? time,
  required YearOrderCard? order,
}) {
  final weeks = _weeksInARow(data.minutes.keys);
  final cardioHours = data.cardioSeconds ~/ _secondsPerHour;
  YearFigure figure(YearFigureKind kind, int value, [int? total]) =>
      (kind: kind, value: value, total: total);
  return [
    // Ohne Platz für einen Hinweis bleibt eine unvollständige Summe weg.
    if (volume != null && !volume.bodyweightMissing)
      figure(YearFigureKind.tonnes, volume.shownTenths),
    if (time != null) figure(YearFigureKind.hours, time.hours),
    if (weeks >= 2) figure(YearFigureKind.weeksInARow, weeks),
    if (order != null)
      figure(YearFigureKind.order, order.matching, order.pairs),
    figure(YearFigureKind.trainingDays, data.minutes.length),
    if (data.setCount > 0) figure(YearFigureKind.sets, data.setCount),
    if (cardioHours > 0) figure(YearFigureKind.cardioHours, cardioHours),
  ].take(_maxClosingFigures).toList();
}

/// Längste Folge von Wochen (Montag bis Sonntag) mit einem Trainingstag.
int _weeksInARow(Iterable<LocalDay> days) {
  final weeks = {for (final day in days) weekStartOf(day)}.toList()..sort();
  var longest = 0;
  var current = 0;
  LocalDay? previous;
  for (final week in weeks) {
    current = previous?.addDays(7) == week ? current + 1 : 1;
    longest = math.max(longest, current);
    previous = week;
  }
  return longest;
}
