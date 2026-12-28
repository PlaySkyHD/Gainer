import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/day_hint.dart';
import 'package:gainer_mobile/domain/models/training/training_analysis.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/training_trends.dart';
import 'package:gainer_mobile/domain/models/training/week_streak.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

/// Donnerstag.
final _today = LocalDay(2026, 10, 22);

const _deload = TrainingRecommendation(kind: RecommendationKind.deload);
const _keep = TrainingRecommendation(kind: RecommendationKind.keepWeight);
const _shortNight = TrainingRecommendation(
  kind: RecommendationKind.keepWeight,
  brake: SleepBrake(340),
);
const _recoveryBrake = RecoveryBrake(
  restingHeartRateBpm: 62,
  averageRestingHeartRateBpm: 56,
  hrvSdnnMs: 38,
  averageHrvSdnnMs: 52,
);
const _recovery = TrainingRecommendation(
  kind: RecommendationKind.keepWeight,
  brake: _recoveryBrake,
);
const _stagnation = TrainingRecommendation(
  kind: RecommendationKind.changeStimulus,
  sessionsSinceBest: 5,
);
const _nextVariant = TrainingRecommendation(
  kind: RecommendationKind.changeStimulus,
  range: (low: 6, high: 12),
);

final _session = AnalysisSession(
  workout: (id: 'w', planId: null),
  day: _today,
  workingSets: 3,
  volumeKg: 2400,
  estimatedOneRepMaxKg: 106.67,
  topWeightKg: 80,
  topSetMinRepetitions: 10,
  topSetMaxRepetitions: 10,
  topLoggedWeightKg: 80,
  ratedSets: 0,
  zeroRirSets: 0,
  bodyweightMissing: false,
);

ExerciseAnalysis _exercise(
  String id,
  TrainingRecommendation recommendation, {
  ExerciseProgressStatus status = ExerciseProgressStatus.progressing,
  bool withoutSession = false,
}) => ExerciseAnalysis(
  exerciseId: id,
  name: id,
  exerciseType: ExerciseKind.strength,
  sessions: const [],
  bestEstimatedOneRepMaxKg: null,
  sessionsSinceBest: 0,
  oneRepMax: (firstKg: null, lastKg: null, changePercent: null),
  topWeightChangePercent: null,
  topRepetitionsChange: null,
  volumeChangePercent: null,
  volumePerWeekKg: 0,
  workingSetsPerWeek: 0,
  status: status,
  fatigueSignals: const [],
  recommendation: recommendation,
  progression: (planId: null, session: withoutSession ? null : _session),
);

TrainingAnalysis _analysis(List<ExerciseAnalysis> exercises) =>
    TrainingAnalysis(
      period: TrendPeriod.threeMonths,
      start: _today.addDays(-84),
      today: _today,
      exercises: exercises,
      overall: const TrainingAnalysisOverall(
        weeks: [],
        weeklyVolumeChangePercent: null,
        exercisesWithFatigue: 0,
        eligibleExercises: 0,
        fatigued: false,
      ),
    );

TrainingPlanModel _plan(String id, List<String> exercises) => TrainingPlanModel(
  planId: id,
  name: id,
  previousValueSource: PreviousValueSource.exercise,
  entries: [
    for (final exercise in exercises)
      PlanEntry(entryId: '$id-$exercise', exerciseId: exercise),
  ],
);

final _plans = [
  _plan('Pull', ['Kreuzheben', 'Rudern', 'Curls']),
  _plan('Push', ['Bankdrücken']),
];

Workout _finished(
  LocalDay day, {
  String? planId,
  List<WorkoutBlock> exercises = const [],
}) => Workout(
  workoutId: 'w-$day',
  title: planId ?? 'Frei',
  startedAtUtc: DateTime.utc(day.year, day.month, day.day, 10),
  endedAtUtc: DateTime.utc(day.year, day.month, day.day, 11),
  previousValueSource: PreviousValueSource.exercise,
  sourcePlanId: planId,
  exercises: exercises,
);

/// Zyklus mit [slots] (null = Ruhetag), dessen erster Slot auf [first] liegt.
TrainingScheduleProjection _cycle(
  List<String?> slots, {
  required LocalDay first,
  List<TrainingScheduleException> exceptions = const [],
  List<Workout> workouts = const [],
  List<TrainingBreak> breaks = const [],
}) => TrainingScheduleProjection(
  schedule: TrainingSchedule(
    scheduleId: 's',
    mode: TrainingScheduleMode.cycle,
    anchorDate: first,
    validFrom: first,
    slots: [for (final id in slots) TrainingScheduleSlot(planId: id)],
    exceptions: exceptions,
  ).withContinuity(ScheduleContinuity(breaks: breaks)),
  plans: _plans,
  workouts: workouts,
  today: _today,
);

/// Heute „Pull“, gestern „Push“ verpasst.
TrainingScheduleProjection _pullTodayPushMissed({
  List<Workout> workouts = const [],
}) => _cycle(['Push', 'Pull'], first: _today.addDays(-1), workouts: workouts);

/// „Push“ vor [daysAgo] Tagen verpasst, seitdem und heute Ruhetag.
TrainingScheduleProjection _missedDaysAgo(int daysAgo) => _cycle([
  'Push',
  for (var i = 0; i < 20; i++) null,
], first: _today.addDays(-daysAgo));

DayHint? _hint(
  TrainingScheduleProjection projection,
  List<ExerciseAnalysis> exercises, {
  bool running = false,
  bool suggestions = true,
}) => dayHint(
  projection: projection,
  analysis: _analysis(exercises),
  running: running,
  suggestionsEnabled: suggestions,
);

void main() {
  test('an einem Pausentag gibt es keinen Hinweis', () {
    TrainingScheduleProjection pausedFrom(LocalDay from) => _cycle(
      ['Push', 'Pull'],
      first: _today.addDays(-1),
      breaks: [TrainingBreak(from: from, through: _today.addDays(6))],
    );
    expect(_hint(pausedFrom(_today), const []), isNull);
    expect(
      _hint(pausedFrom(_today.addDays(1)), const []),
      isA<MissedTrainingHint>(),
    );
  });

  test('ohne Einheit aus dem Plan nur Deload und Stagnation (#1349)', () {
    const braked = TrainingRecommendation(
      kind: RecommendationKind.keepWeight,
      brake: SleepBrake(300),
      range: (low: 6, high: 12),
    );
    DayHint? hint(TrainingRecommendation value, {required bool without}) =>
        _hint(_cycle(['Pull'], first: _today), [
          _exercise('Rudern', value, withoutSession: without),
        ]);

    expect(hint(braked, without: false), isA<ShortNightHint>());
    expect(hint(braked, without: true), isNull);
    expect(hint(_deload, without: true), isA<DeloadHint>());
    expect(hint(_stagnation, without: true), isA<StagnationHint>());
  });

  group('Rangfolge', () {
    final all = [
      _exercise('Curls', _stagnation),
      _exercise('Rudern', _shortNight),
      _exercise('Kreuzheben', _deload),
    ];

    test('Deload, kurze Nacht, verpasst, Stagnation', () {
      final projection = _pullTodayPushMissed();

      expect(
        _hint(projection, all),
        isA<DeloadHint>().having((h) => h.exercise.name, 'name', 'Kreuzheben'),
      );
      expect(_hint(projection, all.sublist(0, 2)), isA<ShortNightHint>());
      expect(
        _hint(projection, all.sublist(0, 1)),
        isA<MissedTrainingHint>().having(
          (h) => h.training.planName,
          'plan',
          'Push',
        ),
      );
      expect(
        _hint(_cycle(['Pull'], first: _today), all.sublist(0, 1)),
        isA<StagnationHint>(),
      );
    });

    test('die erste betroffene Übung im Plan zählt', () {
      final hint = _hint(_pullTodayPushMissed(), [
        _exercise('Rudern', _deload),
        _exercise('Kreuzheben', _deload),
      ]);

      expect((hint! as DeloadHint).exercise.name, 'Kreuzheben');
    });

    test('kurze Nacht nennt alle betroffenen in Planreihenfolge', () {
      final hint = _hint(_pullTodayPushMissed(), [
        _exercise('Curls', _shortNight),
        _exercise('Rudern', _keep),
        _exercise('Kreuzheben', _shortNight),
      ]);

      final night = hint! as ShortNightHint;
      expect(night.exerciseNames, ['Kreuzheben', 'Curls']);
      expect(night.sleepMinutes, 340);
    });
  });

  test('Ruhepuls und HRV auffällig nennt Werte und Übungen, nach dem Deload '
      'und vor dem verpassten Training', () {
    final braked = [
      _exercise('Curls', _recovery),
      _exercise('Kreuzheben', _recovery),
    ];
    final hint = _hint(_pullTodayPushMissed(), braked)! as RecoveryHint;
    expect(hint.exerciseNames, ['Kreuzheben', 'Curls']);
    expect(hint.brake, _recoveryBrake);

    expect(
      _hint(_pullTodayPushMissed(), [...braked, _exercise('Rudern', _deload)]),
      isA<DeloadHint>(),
    );
  });

  test('zu wenige Daten und die nächste Variante zählen nicht', () {
    expect(
      _hint(_cycle(['Pull'], first: _today), [
        _exercise(
          'Kreuzheben',
          _deload,
          status: ExerciseProgressStatus.insufficientData,
        ),
        _exercise('Rudern', _nextVariant),
      ]),
      isNull,
    );
  });

  test('Übungen eines anderen Plans zählen nicht', () {
    expect(
      _hint(_cycle(['Pull'], first: _today), [
        _exercise('Bankdrücken', _deload),
      ]),
      isNull,
    );
  });

  group('zwei heute offene Trainings', () {
    // „Pull“ ist dran, „Push“ von vorgestern liegt zusätzlich auf heute.
    final both = _cycle(
      ['Push', null, 'Pull'],
      first: _today.addDays(-2),
      exceptions: [
        TrainingScheduleException(
          date: _today.addDays(-2),
          planId: 'Push',
          movedToDate: _today,
        ),
      ],
    );

    test('die Übungen beider Pläne zählen', () {
      expect(openPlanIdsOfToday(both), unorderedEquals(['Pull', 'Push']));
      expect(
        _hint(both, [_exercise('Bankdrücken', _deload)]),
        isA<DeloadHint>(),
      );
      expect(
        _hint(both, [_exercise('Kreuzheben', _deload)]),
        isA<DeloadHint>(),
      );
    });

    test('je Übung gilt das Ziel des ersten Plans mit ihr', () {
      TrainingPlanModel plan(String id, Map<String, RepetitionRange> targets) =>
          TrainingPlanModel(
            planId: id,
            name: id,
            previousValueSource: PreviousValueSource.exercise,
            entries: [
              for (final MapEntry(:key, :value) in targets.entries)
                PlanEntry(
                  entryId: '$id-$key',
                  exerciseId: key,
                  repetitionTarget: value,
                ),
            ],
          );
      final plans = [
        plan('A', {'Rudern': (low: 4, high: 6)}),
        plan('B', {'Rudern': (low: 10, high: 12), 'Curls': (low: 8, high: 10)}),
        plan('C', {'Curls': (low: 15, high: 20)}),
      ];
      PlanTarget? target(String exercise, List<String> chosen) =>
          PlanTarget.of(exercise, plans, chosen);

      expect(target('Rudern', ['A', 'B'])!.planId, 'A');
      expect(target('Rudern', ['B', 'A'])!.range, (low: 10, high: 12));
      expect(target('Curls', ['A', 'B'])!.planId, 'B');
      expect(target('Curls', const []), isNull);
    });
  });

  test('laufendes oder heute beendetes Training: kein Hinweis', () {
    final deload = [_exercise('Kreuzheben', _deload)];

    expect(_hint(_pullTodayPushMissed(), deload, running: true), isNull);
    // Auch ein freies Training zählt als heute trainiert.
    expect(
      _hint(_pullTodayPushMissed(workouts: [_finished(_today)]), deload),
      isNull,
    );
  });

  test('Schalter aus oder ohne Analyse: nur das verpasste Training', () {
    final all = [
      _exercise('Kreuzheben', _deload),
      _exercise('Rudern', _shortNight),
      _exercise('Curls', _stagnation),
    ];

    expect(
      _hint(_pullTodayPushMissed(), all, suggestions: false),
      isA<MissedTrainingHint>(),
    );
    expect(
      _hint(_cycle(['Pull'], first: _today), all, suggestions: false),
      isNull,
    );
    expect(
      dayHint(
        projection: _pullTodayPushMissed(),
        analysis: null,
        running: false,
        suggestionsEnabled: true,
      ),
      isA<MissedTrainingHint>(),
    );
  });

  group('verpasst', () {
    test('vor 7 Tagen ja, vor 8 Tagen nein', () {
      expect(_hint(_missedDaysAgo(7), const []), isA<MissedTrainingHint>());
      expect(_hint(_missedDaysAgo(8), const []), isNull);
    });

    test('das jüngste zählt', () {
      final hint = _hint(
        _cycle(['Push', 'Pull', null], first: _today.addDays(-5)),
        const [],
      );

      expect((hint! as MissedTrainingHint).training.date, _today.addDays(-1));
    });

    test('nachgeholt auf heute: kein Hinweis mehr', () {
      final day = _today.addDays(-2);

      expect(
        _hint(
          _cycle(
            ['Push', for (var i = 0; i < 20; i++) null],
            first: day,
            exceptions: [
              TrainingScheduleException(
                date: day,
                planId: 'Push',
                movedToDate: _today,
              ),
            ],
          ),
          const [],
        ),
        isNull,
      );
    });
  });

  test('Reihenfolge: der nächste Plan zählt, verpasst gibt es nicht', () {
    final projection = TrainingScheduleProjection(
      schedule: TrainingSchedule(
        scheduleId: 's',
        mode: TrainingScheduleMode.sequence,
        validFrom: _today.addDays(-20),
        slots: const [
          TrainingScheduleSlot(planId: 'Push'),
          TrainingScheduleSlot(planId: 'Pull'),
        ],
      ),
      plans: _plans,
      workouts: [_finished(_today.addDays(-3), planId: 'Push')],
      today: _today,
    );

    expect(
      _hint(projection, [
        _exercise('Bankdrücken', _deload),
        _exercise('Curls', _stagnation),
      ]),
      isA<StagnationHint>(),
    );
    expect(_hint(projection, const []), isNull);
  });

  // Die Schwelle gehört der Trainingsanalyse; hier zählt, dass der Hinweis
  // ihr an der Grenze folgt.
  group('Schlafbremse der Analyse', () {
    /// Drei Einheiten Kreuzheben mit [repetitions] je Satz.
    DayHint? hintAfter(int sleepMinutes, {required int repetitions}) {
      final workouts = [
        for (final back in [9, 6, 3])
          _finished(
            _today.addDays(-back),
            exercises: [
              WorkoutBlock(
                workoutExerciseId: 'b$back',
                sourceExerciseId: 'Kreuzheben',
                exerciseNameSnapshot: 'Kreuzheben',
                exerciseTypeSnapshot: ExerciseKind.strength,
                sets: [
                  for (var i = 0; i < 3; i++)
                    LoggedSet(
                      setId: 's$back-$i',
                      weightKg: 100,
                      repetitions: repetitions,
                    ),
                ],
              ),
            ],
          ),
      ];
      return dayHint(
        projection: _cycle(['Pull'], first: _today),
        analysis: TrainingAnalysis.compute(
          workouts,
          checkIns: [_checkIn(sleepMinutes)],
          catalog: const [],
          period: TrendPeriod.threeMonths,
          today: _today,
        ),
        running: false,
        suggestionsEnabled: true,
      );
    }

    test('360 Minuten ja, 361 nein', () {
      expect(hintAfter(360, repetitions: 12), isA<ShortNightHint>());
      expect(hintAfter(361, repetitions: 12), isNull);
    });

    test('ohne geplante Steigerung nie', () {
      expect(hintAfter(300, repetitions: 8), isNull);
    });
  });
}

DailyCheckIn _checkIn(int sleepMinutes) => DailyCheckIn(
  localDate: _today.toIso(),
  weightKg: 80,
  caloriesKcal: null,
  proteinGrams: null,
  carbohydrateGrams: null,
  fatGrams: null,
  steps: null,
  sleepMinutes: sleepMinutes,
  createdAtUtc: '2026-10-22T06:00:00Z',
  updatedAtUtc: '2026-10-22T06:00:00Z',
);
