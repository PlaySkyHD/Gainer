import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/set_outliers.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import 'year_review_test_support.dart';

/// [count] Trainings mit zusammen [kg] Volumen.
List<Workout> _withVolume(double kg, {int count = 5}) => [
  for (var i = 0; i < count; i++)
    workout(
      noon(i),
      minutes: 10,
      blocks: [
        block('Heben', [reps(1, kg: i == 0 ? kg - (count - 1) : 1)]),
      ],
    ),
];

/// Trainings einer Übung an den Tagen [days] mit dem Satz dazu.
List<Workout> _series(
  String name,
  List<(int day, double kg, int reps)> sets, {
  ExerciseKind kind = ExerciseKind.strength,
}) => [
  for (final (day, kg, count) in sets)
    workout(
      noon(day),
      minutes: 10,
      blocks: [
        block(name, [reps(count, kg: kg)], kind: kind),
      ],
    ),
];

void main() {
  group('Zeitraum', () {
    test(
      'unter fünf Trainingstagen keine Karten, ab fünf erste und letzte',
      () {
        expect(review(workouts: emptyWorkouts(4)).hasEnoughData, isFalse);
        final five = review(workouts: emptyWorkouts(5, from: 1));
        expect(five.cards, hasLength(2));
        expect(five.cards.first, isA<YearDaysCard>());
        expect(five.cards.last, isA<YearClosingCard>());
      },
    );

    test('zählt nach lokalem Starttag, ohne Laufendes und Gelöschtes', () {
      final silvester = workout(DateTime(2026, 12, 31, 23, 30));
      final newYear = workout(DateTime(2027, 1, 1, 0, 30));
      final before = workout(DateTime(2025, 12, 31, 23, 30));
      final running = workout(noon(3)).copyWith(endedAtUtc: () => null);
      final deleted = workout(noon(4))
          .copyWith(deletedAtUtc: () => noon(5).toUtc());
      expect(
        yearTrainingDays(
          2026,
          workouts: [silvester, newYear, before, running, deleted],
          cardioSessions: [cardio(noon(6)), cardio(noon(6))],
        ),
        {LocalDay(2026, 12, 31), LocalDay(2026, 1, 7)},
      );
    });
  });

  group('Strahlen', () {
    test('Winkel, Länge und Anteile', () {
      final rays = review(
        workouts: [for (var i = 0; i < 4; i++) workout(noon(i), minutes: 50)],
        cardioSessions: [
          cardio(noon(3).add(const Duration(hours: 3)), minutes: 50),
          cardio(noon(9), minutes: 25),
        ],
      ).card<YearDaysCard>()!.rays;
      expect([for (final ray in rays) ray.turn], [0, .1, .2, .3, .9]);
      // 95-%-Wert von [25, 50, 50, 50, 100] ist der größte.
      expect(rays.first.length, closeTo(.625, 1e-9));
      expect(rays[3].length, 1);
      expect(rays[3].strengthShare, .5);
      expect(rays.last.strengthShare, 0);
    });

    test('ein Ausreißer deckelt die übrigen nicht', () {
      final rays = review(
        workouts: [
          for (var i = 0; i < 20; i++)
            workout(noon(i), minutes: i == 0 ? 600 : 60),
        ],
      ).card<YearDaysCard>()!.rays;
      expect(rays.map((ray) => ray.length), everyElement(1));
    });
  });

  group('Volumen', () {
    test('ohne Check-in ist die Summe mit Liegestützen unvollständig', () {
      YearReview withCheckIns(List<LocalDay> days) => review(
        workouts: [
          ..._withVolume(9000),
          workout(
            noon(50),
            blocks: [
              block('Liegestütze', [
                reps(10),
              ], kind: ExerciseKind.bodyweightLoaded),
            ],
          ),
        ],
        checkIns: [for (final day in days) checkIn(day, 80)],
      );
      bool hasTonnes(YearReview review) => review
          .card<YearClosingCard>()!
          .figures
          .any((figure) => figure.kind == YearFigureKind.tonnes);

      for (final missing in [
        withCheckIns([]),
        // Ein späterer Check-in gilt nicht rückwirkend.
        withCheckIns([LocalDay(2026, 6, 1)]),
      ]) {
        final card = missing.card<YearVolumeCard>()!;
        expect(card.volumeKg, 9000);
        expect(card.bodyweightMissing, isTrue);
        expect(hasTonnes(missing), isFalse);
      }

      final complete = withCheckIns([LocalDay(2026, 1, 2)]);
      expect(complete.card<YearVolumeCard>()!.volumeKg, 9800);
      expect(complete.card<YearVolumeCard>()!.bodyweightMissing, isFalse);
      expect(hasTonnes(complete), isTrue);
    });

    test('ab 6 t und fünf Krafttrainings', () {
      expect(
        review(workouts: _withVolume(6000)).card<YearVolumeCard>(),
        isNotNull,
      );
      expect(
        review(workouts: _withVolume(5999)).card<YearVolumeCard>(),
        isNull,
      );
      expect(
        review(
          workouts: _withVolume(9000, count: 4),
          cardioSessions: [cardio(noon(20), minutes: 10)],
        ).card<YearVolumeCard>(),
        isNull,
      );
    });

    test('eine Summe genau auf der Rundungsgrenze rundet auf', () {
      // 4 × 90,1 kg × 12 + 90,8 kg × 19 = 6050 kg, als `double` knapp darunter.
      final result = review(
        workouts: _series('Heben', [
          for (var i = 0; i < 4; i++) (i, 90.1, 12),
          (4, 90.8, 19),
        ]),
      );
      expect(result.card<YearVolumeCard>()!.volumeKg, 6050);
      expect(result.card<YearVolumeCard>()!.shownTenths, 61);
      expect(
        result
            .card<YearClosingCard>()!
            .figures
            .firstWhere((figure) => figure.kind == YearFigureKind.tonnes)
            .value,
        61,
      );
    });

    test('Regler', () {
      const card = YearVolumeCard(volumeKg: 310000);
      expect(
        (card.minTenths, card.maxTenths, card.stepTenths, card.startTenths),
        (100, 8000, 50, 4000),
      );
      // Genau das 1,5-Fache reicht noch.
      expect(const YearVolumeCard(volumeKg: 10666).maxTenths, 160);
      expect(const YearVolumeCard(volumeKg: 10667).maxTenths, 800);
      expect(const YearVolumeCard(volumeKg: 2e7).maxTenths, 160000);
    });

    test('Anzeige und Vergleichsobjekt', () {
      expect(const YearVolumeCard(volumeKg: 12340).shownTenths, 123);
      expect(const YearVolumeCard(volumeKg: 310400).shownTenths, 3100);
      expect(
        const YearVolumeCard(volumeKg: 123499).object,
        YearVolumeObject.elephant,
      );
      expect(
        const YearVolumeCard(volumeKg: 123500).object,
        YearVolumeObject.blueWhale,
      );
      expect(
        const YearVolumeCard(volumeKg: 6935000).object,
        YearVolumeObject.eiffelTower,
      );
    });

    test('Aufwärmsätze nach Einstellung der Statistik', () {
      final workouts = [
        for (var i = 0; i < 5; i++)
          workout(
            noon(i),
            blocks: [
              block('Heben', [
                reps(10, kg: 100),
                reps(10, kg: 50, type: SetType.warmup),
              ]),
            ],
          ),
      ];
      expect(review(workouts: workouts).card<YearVolumeCard>(), isNull);
      expect(
        review(
          workouts: workouts,
          includeWarmups: true,
        ).card<YearVolumeCard>()?.volumeKg,
        7500,
      );
    });
  });

  group('Zeit', () {
    test('ab fünf Stunden', () {
      expect(
        review(workouts: emptyWorkouts(5, minutes: 60)).card<YearTimeCard>(),
        isNotNull,
      );
      expect(
        review(workouts: emptyWorkouts(5, minutes: 59)).card<YearTimeCard>(),
        isNull,
      );
    });

    test('zählt Überlappung und Pausen nicht doppelt', () {
      final start = noon(0);
      final time = review(
        workouts: [
          workout(start, minutes: 120),
          ...emptyWorkouts(4, from: 1, minutes: 90),
        ],
        cardioSessions: [
          cardio(
            start.add(const Duration(minutes: 90)),
            minutes: 60,
            pauses: const [
              CardioPause(startOffsetSeconds: 0, endOffsetSeconds: 600),
            ],
          ),
        ],
      ).card<YearTimeCard>()!;
      // Kraft 120 − 20 + 360, Cardio 60 − 10.
      expect(time.totalSeconds, (100 + 360 + 50) * 60);
      expect(time.cardioSeconds, 50 * 60);
      expect(time.typicalStrengthMinutes, 90);
    });

    test('genau 5 Stunden aus ungeraden Dauern reichen', () {
      // Zusammen 18000 s, als Summe von `double` knapp darunter.
      const milliseconds = [3599000, 3599900, 3600200, 3600300, 3600600];
      DateTime end(int day) =>
          noon(day).add(Duration(milliseconds: milliseconds[day])).toUtc();
      final strength = review(
        workouts: [
          for (var i = 0; i < 5; i++)
            workout(noon(i)).copyWith(endedAtUtc: () => end(i)),
        ],
      ).card<YearTimeCard>()!;
      expect(strength.hours, 5);

      final onlyCardio = review(
        cardioSessions: [
          for (var i = 0; i < 5; i++)
            CardioSession(
              sessionId: 'ungerade-$i',
              startedAtUtc: noon(i).toUtc(),
              endedAtUtc: end(i),
              heartRateBpm: const [],
              rrIntervalsMs: const [],
              createdAtUtc: noon(i).toUtc(),
              updatedAtUtc: noon(i).toUtc(),
            ),
        ],
      );
      expect(onlyCardio.card<YearTimeCard>()!.cardioSeconds, 5 * 3600);
      expect(
        onlyCardio
            .card<YearClosingCard>()!
            .figures
            .firstWhere((figure) => figure.kind == YearFigureKind.cardioHours)
            .value,
        5,
      );
    });

    test('volle Tage und Rest', () {
      const day = YearTimeCard(
        totalSeconds: 76.9 * 3600,
        cardioSeconds: 0,
        typicalStrengthMinutes: null,
      );
      expect((day.hours, day.fullDays, day.remainingHours), (76, 3, 4));
    });
  });

  group('Reihenfolge', () {
    List<Workout> fromPlans(String order) => [
      for (final (index, plan) in order.split('').indexed)
        workout(noon(index), minutes: 10, planId: plan),
    ];
    YearOrderCard? orderOf(String order, {List<String>? plans}) => review(
      workouts: fromPlans(order),
      schedule: sequence(plans ?? ['a', 'b', 'c']),
    ).card<YearOrderCard>();

    test('ab zehn Folgepaaren', () {
      expect(orderOf('abcabcabcab')?.pairs, 10);
      expect(orderOf('abcabcabca'), isNull);
      expect(orderOf('aaaaaaaaaaaaa', plans: ['a']), isNull);
    });

    test('ab 80 Prozent, mit Lücken im Raster', () {
      // Zwei von zehn falsch: b→a (c übersprungen), a→c (b übersprungen).
      final card = orderOf('abacabcabca')!;
      expect((card.matching, card.pairs), (8, 10));
      expect(card.cells.where((cell) => !cell), hasLength(2));
      expect(orderOf('abacabacabc'), isNull);
    });

    test('fremde Pläne zählen nicht, Cardio allein schon', () {
      final card = review(
        workouts: [
          ...fromPlans('abcabcabca'),
          workout(noon(3).add(const Duration(hours: 2)), planId: 'x'),
        ],
        cardioSessions: [cardio(noon(10), completedPlanId: 'b')],
        schedule: sequence(['a', 'b', 'c']),
      ).card<YearOrderCard>()!;
      expect((card.matching, card.pairs), (10, 10));
    });

    test('bei gleichem Ende entscheidet die ID', () {
      YearOrderCard? withIds(String first, String second) => review(
        workouts: [
          ...fromPlans('abcabcabcab'),
          workout(noon(20), minutes: 10, planId: 'c', id: first),
          workout(noon(20), minutes: 10, planId: 'a', id: second),
        ],
        schedule: sequence(['a', 'b', 'c']),
      ).card<YearOrderCard>();

      expect(withIds('1', '2')?.matching, 12);
      expect(withIds('2', '1')?.matching, 10);
    });

    test('nur im Modus Reihenfolge', () {
      expect(
        review(workouts: fromPlans('abcabcabcab')).card<YearOrderCard>(),
        isNull,
      );
    });
  });

  group('Muskeln', () {
    YearMusclesCard? musclesOf(int chest, int lats) => review(
      workouts: [
        ...emptyWorkouts(4),
        workout(
          noon(10),
          blocks: [
            block('Drücken', [
              for (var i = 0; i < chest; i++) reps(1, kg: 1),
              reps(1, kg: 1, type: SetType.warmup),
            ]),
            block('Ziehen', [for (var i = 0; i < lats; i++) reps(1, kg: 1)]),
          ],
        ),
      ],
      catalog: [
        exercise(
          'Drücken',
          primary: [Muscle.chest],
          secondary: [Muscle.triceps],
        ),
        exercise('Ziehen', primary: [Muscle.lats]),
      ],
      includeWarmups: true,
    ).card<YearMusclesCard>();

    test('ab zehn Sätzen und nur mit klarem ersten Platz', () {
      expect(musclesOf(9, 3), isNull);
      expect(musclesOf(10, 10), isNull);
      expect(musclesOf(10, 9)!.top, [
        (muscle: Muscle.chest, sets: 10.0),
        (muscle: Muscle.lats, sets: 9.0),
        (muscle: Muscle.triceps, sets: 5.0),
      ]);
    });
  });

  group('Mehr Gewicht', () {
    YearWeightsCard? weightsOf(List<Workout> workouts) =>
        review(workouts: [...emptyWorkouts(5, from: 100), ...workouts])
            .card<YearWeightsCard>();
    List<Workout> rising(String name, double to, {int lastDay = 14}) =>
        _series(name, [(0, 40, 8), (1, 90, 8), (lastDay, to, 8)]);

    test('ab zwei Übungen, sortiert nach Steigerung, dann Name', () {
      expect(weightsOf(rising('A', 50)), isNull);
      final card = weightsOf([
        ...rising('C', 50),
        ...rising('B', 50),
        ...rising('A', 45),
      ])!;
      expect([for (final row in card.rows) row.name], ['B', 'C', 'A']);
      expect((card.rows.first.fromKg, card.rows.first.toKg), (40, 50));
    });

    test('zählt alle und zeigt fünf', () {
      final card = weightsOf([
        for (final name in ['A', 'B', 'C', 'D', 'E', 'F']) ...rising(name, 50),
      ])!;
      expect((card.exerciseCount, card.rows.length), (6, 5));
    });

    test('braucht 14 Tage, drei Trainings und mehr Gewicht', () {
      final other = rising('A', 50);
      expect(weightsOf([...other, ...rising('B', 50, lastDay: 13)]), isNull);
      expect(weightsOf([...other, ...rising('B', 40)]), isNull);
      expect(
        weightsOf([
          ...other,
          ..._series('B', [(0, 40, 8), (20, 50, 8)]),
        ]),
        isNull,
      );
      expect(
        weightsOf([
          ...other,
          ..._series('B', [
            (0, 0, 8),
            (1, 5, 8),
            (20, 9, 8),
          ], kind: ExerciseKind.bodyweightLoaded),
        ]),
        isNull,
      );
    });
  });

  group('Eine Übung', () {
    YearExerciseCard? exerciseOf(List<Workout> workouts) =>
        review(workouts: [...emptyWorkouts(5, from: 100), ...workouts])
            .card<YearExerciseCard>();

    test('ab zwei Wiederholungen mehr mit demselben Gewicht', () {
      final series = _series('Rudern', [(0, 45, 9), (1, 45, 8), (14, 45, 11)]);
      expect(exerciseOf(series)?.repetitions, [9, 8, 11]);
      expect(
        exerciseOf(_series('Rudern', [(0, 45, 9), (1, 45, 8), (14, 45, 10)])),
        isNull,
      );
      expect(
        exerciseOf(_series('Rudern', [(0, 45, 9), (1, 45, 8), (13, 45, 12)])),
        isNull,
      );
      expect(
        exerciseOf(_series('Rudern', [(0, 45, 9), (1, 50, 8), (14, 45, 12)])),
        isNull,
      );
    });

    test('Rangfolge: Differenz, Trainings, Name, Gewicht', () {
      List<Workout> gain(String name, int by, {int extra = 0}) =>
          _series(name, [
            (0, 45, 9),
            for (var i = 0; i <= extra; i++) (1 + i, 45, 9),
            (20, 45, 9 + by),
          ]);
      expect(exerciseOf([...gain('A', 2), ...gain('B', 3)])?.name, 'B');
      expect(
        exerciseOf([...gain('A', 2), ...gain('B', 2, extra: 1)])?.name,
        'B',
      );
      expect(exerciseOf([...gain('B', 2), ...gain('A', 2)])?.name, 'A');
      // Dieselbe Übung mit zwei Gewichten, sonst gleich.
      for (final weights in [
        [45.0, 40.0],
        [40.0, 45.0],
      ]) {
        final twoWeights = _series('A', [
          for (final (day, count) in [(0, 9), (1, 9), (20, 11)])
            for (final kg in weights) (day, kg, count),
        ]);
        expect(exerciseOf(twoWeights)?.weightKg, 45, reason: '$weights');
      }
    });

    test('höchstens acht Stapel mit erstem und letztem', () {
      final card = exerciseOf(
        _series('Rudern', [for (var i = 0; i < 15; i++) (i * 2, 45, 5 + i)]),
      )!;
      expect(card.repetitions, [5, 7, 9, 11, 13, 15, 17, 19]);
    });

    test('nicht die Übungen aus „Mehr Gewicht“', () {
      final both = [
        for (final name in ['A', 'B'])
          for (final (day, count) in [(0, 5), (7, 8), (14, 12)])
            workout(
              noon(day),
              blocks: [
                block(name, [
                  reps(count, kg: 40),
                  reps(1, kg: 50 + day.toDouble()),
                ]),
              ],
            ),
      ];
      expect(exerciseOf(both), isNull);
      expect(
        exerciseOf([
          ...both,
          ..._series('C', [(0, 45, 5), (7, 45, 6), (14, 45, 7)]),
        ])?.name,
        'C',
      );
    });
  });

  group('Besondere Tage', () {
    YearSpecialDaysCard? daysOf(
      List<Workout> workouts, [
      List<CardioSession> sessions = const [],
    ]) => review(
      workouts: [...emptyWorkouts(5, from: 100), ...workouts],
      cardioSessions: sessions,
    ).card<YearSpecialDaysCard>();

    test('Weihnachten vor Feiertagen, sonst die spätesten drei', () {
      final christmas = daysOf([
        workout(DateTime(2026, 5, 1, 12)),
        workout(DateTime(2026, 12, 25, 12)),
      ])!;
      expect(christmas.christmas, isTrue);
      expect(christmas.days.single.day, LocalDay(2026, 12, 25));
      final holidays = daysOf([
        workout(DateTime(2026, 1, 1, 12)),
        workout(DateTime(2026, 5, 1, 12)),
        workout(DateTime(2026, 10, 3, 12)),
        workout(DateTime(2026, 12, 31, 12)),
      ])!;
      expect(holidays.christmas, isFalse);
      expect([for (final day in holidays.days) day.day.month], [5, 10, 12]);
      expect(daysOf([]), isNull);
    });

    test('die längste Einheit des Tages', () {
      final day = DateTime(2026, 12, 24, 8);
      final card = daysOf(
        [workout(day, minutes: 45, title: 'Push')],
        [cardio(day.add(const Duration(hours: 3)), minutes: 50)],
      )!;
      expect(card.days.single.cardioMinutes, 50);
      expect(card.days.single.sets, isNull);
    });
  });

  group('Körpergewicht', () {
    YearBodyweightCard? weightOf(List<double> weights, {int lastDay = 28}) =>
        review(
          workouts: emptyWorkouts(5),
          checkIns: [
            for (final (index, kg) in weights.indexed)
              checkIn(
                LocalDay(
                  2026,
                  3,
                  1,
                ).addDays(index == weights.length - 1 ? lastDay : index),
                kg,
              ),
          ],
        ).card<YearBodyweightCard>();

    test('sechs Check-ins über 28 Tage', () {
      final weights = [82.0, 82.0, 82.0, 80.0, 80.0, 80.0];
      expect(weightOf(weights)?.changeKg, -2);
      expect(weightOf(weights.sublist(1)), isNull);
      expect(weightOf(weights, lastDay: 27), isNull);
    });

    test('ab gerundet 0,5 kg', () {
      expect(weightOf([80, 80, 80, 80.45, 80.45, 80.45])?.changeKg, .5);
      expect(weightOf([80, 80, 80, 80.45, 80.45, 80.44]), isNull);
    });
  });

  group('Abschluss', () {
    List<YearFigureKind> kindsOf(YearReview review) => [
      for (final figure in review.card<YearClosingCard>()!.figures) figure.kind,
    ];

    test('füllt fehlende Karten mit Tagen, Sätzen und Cardio auf', () {
      expect(
        kindsOf(
          review(
            workouts: [
              for (var i = 0; i < 5; i++)
                workout(
                  noon(i * 14),
                  minutes: 10,
                  blocks: [
                    block('Heben', [reps(1, kg: 1)]),
                  ],
                ),
            ],
            cardioSessions: [cardio(noon(0), minutes: 200)],
          ),
        ),
        [
          YearFigureKind.trainingDays,
          YearFigureKind.sets,
          YearFigureKind.cardioHours,
        ],
      );
    });

    test('Wochen am Stück von Montag bis Sonntag', () {
      // Sonntag, 4. Januar, und Montag, 5. Januar: zwei Wochen.
      final figures = review(
        workouts: [
          workout(DateTime(2026, 1, 4, 12), minutes: 10),
          workout(DateTime(2026, 1, 5, 12), minutes: 10),
          ...emptyWorkouts(3, from: 60),
        ],
      ).card<YearClosingCard>()!.figures;
      expect(figures.first, (
        kind: YearFigureKind.weeksInARow,
        value: 2,
        total: null,
      ));
    });

    test('höchstens vier', () {
      expect(
        kindsOf(
          review(
            workouts: [
              for (var i = 0; i < 20; i++)
                workout(
                  noon(i),
                  planId: i.isEven ? 'a' : 'b',
                  blocks: [
                    block('Heben', [reps(10, kg: 100)]),
                  ],
                ),
            ],
            schedule: sequence(['a', 'b']),
          ),
        ),
        [
          YearFigureKind.tonnes,
          YearFigureKind.hours,
          YearFigureKind.weeksInARow,
          YearFigureKind.order,
        ],
      );
    });
  });

  group('Lange Reihen', () {
    YearVolumeCard? volumeOf(List<List<LoggedSet>> days) => review(
      workouts: [
        for (final (i, sets) in days.indexed)
          workout(noon(i), minutes: 10, blocks: [block('Heben', sets)]),
      ],
    ).card<YearVolumeCard>();

    test('250 Einheiten mit zusammen genau 250 Stunden', () {
      final result = review(
        workouts: [
          for (var i = 0; i < 250; i++)
            workout(noon(i)).copyWith(
              endedAtUtc: () =>
                  noon(i)
                      .add(Duration(milliseconds: i == 0 ? 3596016 : 3600016))
                      .toUtc(),
            ),
        ],
      );
      expect(result.card<YearTimeCard>()!.hours, 250);
    });

    test('250 Trainings mit zusammen genau 1766,5 t', () {
      final card = volumeOf([
        for (var i = 0; i < 250; i++)
          [
            for (var set = 0; set < 4; set++)
              i == 0 ? reps(8, kg: 93.2) : reps(13, kg: 136.2),
          ],
      ])!;
      expect(card.shownTenths, 17670);
    });

    test('in Pfund erfasst genau 6 t', () {
      final card = volumeOf([
        for (var i = 0; i < 4; i++) [reps(12, kg: WeightUnit.lbs.toKg(220.06))],
        [reps(12, kg: WeightUnit.lbs.toKg(222.07))],
      ]);
      expect(card?.volumeKg, 6000);
    });

    test('größte erlaubte Eingaben laufen nicht über', () {
      final card = volumeOf([
        for (var i = 0; i < 5; i++)
          [for (var set = 0; set < 200; set++) reps(10000, kg: 10000)],
      ])!;
      expect(card.volumeKg, 1e11);
    });

    test('auf jeder Rundungsgrenze wie ganzzahlig gerechnet', () {
      final random = Random(1332);
      for (var run = 0; run < 200; run++) {
        final days = <List<LoggedSet>>[];
        var hundredths = 0;
        for (var i = 0; i < 5 + random.nextInt(250); i++) {
          final weight = 100 * (10 + random.nextInt(150)) + random.nextInt(100);
          final count = 1 + random.nextInt(20);
          hundredths += 3 * weight * count;
          days.add([
            for (var set = 0; set < 3; set++) reps(count, kg: weight / 100),
          ]);
        }
        // Der letzte Satz füllt bis zur nächsten halben Anzeigestelle auf.
        final step = hundredths < 9900000 ? 10000 : 100000;
        final target = (hundredths ~/ step + 1) * step + step ~/ 2;
        days.add([reps(1, kg: (target - hundredths) / 100)]);
        final expected = (target ~/ step + 1) * (step ~/ 10000);

        // Unter 6 t gibt es keine Karte.
        if (target < 600000) continue;
        expect(volumeOf(days)!.shownTenths, expected, reason: 'Lauf $run');
      }
    });

    test('Summen stimmen mit ganzzahliger Rechnung überein', () {
      final random = Random(1332);
      for (var run = 0; run < 30; run++) {
        var hundredths = 0;
        var strengthMs = 0;
        var cardioMs = 0;
        final workouts = <Workout>[];
        final sessions = <CardioSession>[];
        for (var i = 0; i < 200; i++) {
          final sets = <LoggedSet>[];
          for (var set = 0; set < 3; set++) {
            final weight = 1000 + random.nextInt(20000);
            final count = 1 + random.nextInt(20);
            hundredths += weight * count;
            sets.add(reps(count, kg: weight / 100));
          }
          final ms = 600000 + random.nextInt(3000000);
          strengthMs += ms;
          workouts.add(
            workout(noon(i), blocks: [block('Heben', sets)]).copyWith(
              endedAtUtc: () => noon(i).add(Duration(milliseconds: ms)).toUtc(),
            ),
          );
          final run = 600000 + random.nextInt(3000000);
          cardioMs += run;
          final start = noon(i).add(const Duration(hours: 3));
          sessions.add(
            CardioSession(
              sessionId: 'lauf-$i',
              startedAtUtc: start.toUtc(),
              endedAtUtc: start.add(Duration(milliseconds: run)).toUtc(),
              heartRateBpm: const [],
              rrIntervalsMs: const [],
              createdAtUtc: start.toUtc(),
              updatedAtUtc: start.toUtc(),
            ),
          );
        }
        final result = review(workouts: workouts, cardioSessions: sessions);
        expect(result.card<YearVolumeCard>()!.volumeKg, hundredths / 100);
        final time = result.card<YearTimeCard>()!;
        expect(time.totalSeconds, (strengthMs + cardioMs) / 1000);
        expect(time.cardioSeconds, cardioMs / 1000);
      }
    });
  });

  test('entfernte offene Sätze wirken, als hätte es sie nie gegeben', () {
    final random = Random(1332);
    for (var run = 0; run < 40; run++) {
      final clean = <Workout>[];
      final dirty = <Workout>[];
      final typos = <String>{};
      for (var day = 0; day < 30; day++) {
        final names = ['Heben', 'Rudern', 'Drücken']..shuffle(random);
        final cleanBlocks = <WorkoutBlock>[];
        final dirtyBlocks = <WorkoutBlock>[];
        for (final name in names.take(2)) {
          final sets = [
            for (var i = 0; i < 3; i++)
              reps(8 + random.nextInt(5), kg: 40 + random.nextInt(8) * 2.5),
          ];
          final base = block(name, sets);
          cleanBlocks.add(base);
          final typo = random.nextInt(8) == 0
              ? reps(
                  random.nextBool() ? 101 : 10,
                  kg: random.nextBool() ? 4 : 400,
                )
              : null;
          if (typo != null) typos.add(typo.setId);
          dirtyBlocks.add(base.copyWith(sets: [...sets, ?typo]));
        }
        final base = workout(noon(day * 3), blocks: cleanBlocks);
        clean.add(base);
        dirty.add(base.copyWith(exercises: dirtyBlocks));
      }
      final open = {
        for (final outlier in findSetOutliers(dirty, checks: (_) => true))
          outlier.set.setId,
      };
      expect(open, typos);
      expect(
        _describe(
          review(workouts: [for (final w in dirty) withoutSets(w, open)]),
        ),
        _describe(review(workouts: clean)),
      );
    }
  });
}

/// Alle Werte des Rückblicks als vergleichbarer Text.
String _describe(YearReview review) => [
  review.trainingDays,
  for (final card in review.cards)
    switch (card) {
      YearDaysCard(:final rays) => [
        for (final ray in rays) (ray.day, ray.turn, ray.length),
      ],
      YearVolumeCard(:final volumeKg) => volumeKg,
      YearTimeCard(:final totalSeconds) => totalSeconds,
      YearOrderCard(:final cells) => cells,
      YearMusclesCard(:final top) => top,
      YearWeightsCard(:final rows) => rows,
      YearExerciseCard(:final name, :final repetitions) => (name, repetitions),
      YearSpecialDaysCard(:final days) => days,
      YearBodyweightCard(:final changeKg) => changeKg,
      YearClosingCard(:final figures) => figures,
    },
].join('\n');
