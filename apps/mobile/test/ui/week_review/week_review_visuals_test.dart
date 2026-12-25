import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/training_statistics.dart';
import 'package:gainer_mobile/domain/models/training/week_streak.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_sheet.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_strip.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_visuals.dart';

final _monday = LocalDay(2026, 11, 23);
final _today = LocalDay(2026, 11, 30);

WeekReviewDay _day(
  int offset, {
  int workouts = 0,
  int? kilocalories,
  int? proteinGrams,
  WeekReviewTargetStatus? calories,
  WeekReviewTargetStatus? protein,
  int? steps,
  int? cardioMinutes,
}) => (
  date: _monday.addDays(offset),
  workouts: workouts,
  kilocalories: kilocalories,
  proteinGrams: proteinGrams,
  calories: calories,
  protein: protein,
  steps: steps,
  cardioMinutes: cardioMinutes,
);

List<WeekReviewDay> _week(Map<int, WeekReviewDay> days) => [
  for (var offset = 0; offset < 7; offset++) days[offset] ?? _day(offset),
];

WeekReviewTraining _training({
  int trainingDays = 3,
  int? weeklyGoal = 4,
  int? change = 12,
  int records = 1,
}) => WeekReviewTraining(
  trainingDays: trainingDays,
  weeklyGoal: weeklyGoal,
  workouts: trainingDays,
  sets: 40,
  volumeKg: 4520,
  previousVolumeKg: change == null ? 0 : 4000,
  volumeChangePercent: change,
  records: [
    for (var i = 0; i < records; i++)
      (
        exerciseId: 'e$i',
        exerciseName: 'Übung $i',
        kind: RecordKind.maxWeight,
        value: 100,
      ),
  ],
);

const _nutrition = WeekReviewNutrition(
  loggedDays: 6,
  averageKilocalories: 2300,
  averageProteinGrams: 140,
  caloriesHitDays: 5,
  caloriesTargetDays: 6,
  proteinHitDays: 4,
  proteinTargetDays: 6,
);

const _weight = WeekReviewWeight(
  averageWeightKg: 82.4,
  changeKg: -0.4,
  weighInDays: 3,
  goal: null,
);

void main() {
  group('weekReviewLevel', () {
    test('Stufen relativ zum Maximum der Woche', () {
      expect(weekReviewLevel(2000, 12000), 1);
      expect(weekReviewLevel(8000, 12000), 3);
      expect(weekReviewLevel(12000, 12000), 4);
    });

    test('kleinster Wert ist Stufe 1, fehlender Wert leer', () {
      expect(weekReviewLevel(1, 12000), 1);
      expect(weekReviewLevel(0, 12000), 1);
      expect(weekReviewLevel(null, 12000), isNull);
    });

    test('Maximum 0: jeder Wert Stufe 1', () {
      expect(weekReviewLevel(0, 0), 1);
    });
  });

  test('Zielstatus als Form', () {
    expect(
      weekReviewTargetCell(WeekReviewTargetStatus.hit).shape,
      WeekReviewCellShape.filled,
    );
    expect(
      weekReviewTargetCell(WeekReviewTargetStatus.missed).shape,
      WeekReviewCellShape.outline,
    );
    expect(
      weekReviewTargetCell(WeekReviewTargetStatus.noTarget).shape,
      WeekReviewCellShape.neutral,
    );
    expect(weekReviewTargetCell(null).shape, WeekReviewCellShape.empty);
  });

  group('weekReviewStripRows', () {
    test('Reihenfolge und Zellen; Bereiche ohne Daten entfallen', () {
      final review = WeekReview(
        weekStart: _monday,
        training: _training(),
        steps: (average: 7333, days: 3),
        days: _week({
          0: _day(0, workouts: 1, steps: 2000),
          2: _day(2, steps: 8000),
          4: _day(4, workouts: 2, steps: 12000),
        }),
      );

      final rows = weekReviewStripRows(review);

      expect([for (final row in rows) row.label], ['Training', 'Schritte']);
      expect(
        [for (final cell in rows[0].cells) cell.shape.name],
        [
          'filled', 'empty', 'empty', 'empty', 'filled', 'empty', 'empty', //
        ],
      );
      expect(
        [for (final cell in rows[1].cells) cell.level],
        [
          1, 0, 3, 0, 4, 0, 0, //
        ],
      );
      expect(rows[1].cells[1].shape, WeekReviewCellShape.empty);
    });

    test('alle Zeilen in fester Reihenfolge', () {
      final review = WeekReview(
        weekStart: _monday,
        training: _training(),
        nutrition: _nutrition,
        cardio: (sessions: 1, totalMinutes: 35, targetMinutes: 20),
        steps: (average: 100, days: 1),
        days: _week({0: _day(0, steps: 100, cardioMinutes: 35)}),
      );

      expect(
        [for (final row in weekReviewStripRows(review)) row.label],
        ['Training', 'Kalorien', 'Protein', 'Schritte', 'Cardio'],
      );
    });

    test('leere Tagesliste (Woche nicht lesbar): kein Streifen', () {
      final review = WeekReview(weekStart: _monday, training: _training());

      expect(weekReviewHasDays(review), isFalse);
      expect(weekReviewStripRows(review), isEmpty);
      expect(weekReviewTrainingDaysSpoken(review), '');
    });
  });

  group('weekReviewTiles', () {
    test('volle Woche: vier Kacheln in fester Reihenfolge', () {
      final tiles = weekReviewTiles(
        WeekReview(
          weekStart: _monday,
          training: _training(),
          nutrition: _nutrition,
          weight: _weight,
        ),
        WeightUnit.kg,
      );

      expect(
        [for (final tile in tiles) tile.area],
        [
          WeekReviewArea.training,
          WeekReviewArea.volume,
          WeekReviewArea.nutrition,
          WeekReviewArea.weight,
        ],
      );
      expect(tiles[0].value, '3/4');
      expect(tiles[0].progress, 0.75);
      expect(tiles[1].value, '↑ +12 %');
      expect(tiles[1].detail, '1 neuer Rekord');
      expect(tiles[2].value, '5/6');
      expect(tiles[2].detail, 'Protein 4/6');
      expect(tiles[3].value, '82,4 kg');
      expect(tiles[3].detail, '↓ −0,4 kg');
    });

    test('Training ohne Ziel, ohne Vorwoche, mehrere Rekorde', () {
      final tiles = weekReviewTiles(
        WeekReview(
          weekStart: _monday,
          training: _training(weeklyGoal: null, change: null, records: 2),
        ),
        WeightUnit.kg,
      );

      expect(tiles[0].value, '3');
      expect(tiles[0].progress, isNull);
      expect(tiles[1].value, '4.520 kg');
      expect(tiles[1].label, 'Volumen');
      expect(tiles[1].detail, '2 neue Rekorde');
    });

    test('Volumen gleich, weniger und ohne Rekord', () {
      expect(weekReviewPercentChange(0), '=');
      expect(weekReviewPercentChange(-5), '↓ −5 %');
      final tiles = weekReviewTiles(
        WeekReview(weekStart: _monday, training: _training(records: 0)),
        WeightUnit.kg,
      );
      expect(tiles[1].detail, isNull);
    });

    test('nur Gewicht: eine Kachel; nur Schritte: keine', () {
      expect(
        weekReviewTiles(
          WeekReview(weekStart: _monday, weight: _weight),
          WeightUnit.kg,
        ),
        hasLength(1),
      );
      expect(
        weekReviewTiles(
          WeekReview(weekStart: _monday, steps: (average: 5, days: 1)),
          WeightUnit.kg,
        ),
        isEmpty,
      );
    });

    test('Ernährung ohne Ziele: erfasste Tage ohne Skala', () {
      const nutrition = WeekReviewNutrition(
        loggedDays: 5,
        averageKilocalories: 2000,
        averageProteinGrams: null,
        caloriesHitDays: 0,
        caloriesTargetDays: 0,
        proteinHitDays: 0,
        proteinTargetDays: 0,
      );
      final tile = weekReviewTiles(
        WeekReview(weekStart: _monday, nutrition: nutrition),
        WeightUnit.kg,
      ).single;

      expect(tile.value, '5/7');
      expect(tile.label, 'Tage erfasst');
      expect(tile.progress, isNull);
      expect(tile.detail, isNull);
    });

    test('Gewicht unverändert und ohne Vorwoche', () {
      expect(weekReviewWeightTrend(0.01, WeightUnit.kg), 'unverändert');
      expect(weekReviewWeightTrend(0.2, WeightUnit.kg), '↑ +0,2 kg');
      const weight = WeekReviewWeight(
        averageWeightKg: 82.4,
        changeKg: null,
        weighInDays: 1,
        goal: null,
      );
      final tile = weekReviewTiles(
        WeekReview(weekStart: _monday, weight: weight),
        WeightUnit.kg,
      ).single;
      expect(tile.detail, isNull);
    });
  });

  group('Texte', () {
    final full = _day(
      0,
      workouts: 1,
      kilocalories: 2310,
      proteinGrams: 142,
      calories: WeekReviewTargetStatus.hit,
      protein: WeekReviewTargetStatus.missed,
      steps: 8432,
      cardioMinutes: 35,
    );

    test('Detailzeile eines Tages', () {
      expect(
        weekReviewDayText(full, today: _today),
        'Mo., 23. Nov. · 1 Training · 2.310 kcal (Ziel getroffen) · '
        '142 g Protein (Ziel verfehlt) · 8.432 Schritte · 35 min Cardio',
      );
      expect(
        weekReviewDayText(_day(1), today: _today),
        'Di., 24. Nov. · Keine Einträge',
      );
    });

    test('VoiceOver einer Tagesspalte', () {
      expect(
        weekReviewDaySpoken(full, today: _today),
        'Montag, 23. November: 1 Training, 2.310 Kilokalorien, '
        'Kalorienziel getroffen, 142 Gramm Protein, Proteinziel verfehlt, '
        '8.432 Schritte, 35 Minuten Cardio',
      );
      expect(
        weekReviewDaySpoken(_day(6), today: _today),
        'Sonntag, 29. November: keine Einträge',
      );
    });

    test('Karte: Sätze und Trainingstage', () {
      final review = WeekReview(
        weekStart: _monday,
        training: _training(),
        days: _week({
          0: _day(0, workouts: 1),
          2: _day(2, workouts: 1),
          4: _day(4, workouts: 1),
        }),
      );

      expect(
        weekReviewCardLabel(
          spokenPeriod: '23. bis 29. November',
          summary: ['3 von 4 Trainingstagen.'],
          fallback: 'Fallback',
          review: review,
        ),
        'Deine Woche, 23. bis 29. November, 3 von 4 Trainingstagen. '
        'Training am Montag, Mittwoch und Freitag.',
      );
      expect(
        weekReviewCardLabel(
          spokenPeriod: '23. bis 29. November',
          summary: const [],
          fallback: 'Fallback',
          review: WeekReview(weekStart: _monday),
        ),
        'Deine Woche, 23. bis 29. November, Fallback',
      );
    });
  });

  test('Sheet: Abschnitte mit Leitzahl und Skala zum Ziel', () {
    final sections = weekReviewSections(
      WeekReview(
        weekStart: _monday,
        training: _training(),
        nutrition: _nutrition,
        weight: _weight,
      ),
      unit: WeightUnit.kg,
      cardioTargetMinutes: 150,
    );

    expect(
      [for (final s in sections) s.title],
      ['Training', 'Ernährung', 'Gewicht', 'Cardio', 'Schritte', 'Wasser'],
    );
    final training = sections[0];
    expect(training.area, WeekReviewArea.training);
    expect(training.leads.single.value, '3/4');
    expect(training.leads.single.progress, 0.75);
    expect(
      [for (final row in training.rows) row.label],
      [
        'Trainings',
        'Sätze',
        'Volumen',
        'Volumen zur Vorwoche',
        'Neuer Rekord: Übung 0',
      ],
    );
    expect(training.rows[3].value, '↑ +12 %');
    expect([for (final lead in sections[1].leads) lead.value], ['5/6', '4/6']);
    expect(sections[2].leads.single.detail, '↓ −0,4 kg zur Vorwoche');
    expect(sections[3].leads, isEmpty);
    expect(sections[3].rows, isEmpty);
  });

  test('letzte Zeile des Trainings nennt Serie und Pause', () {
    WeekReviewRow? row(int weeks, {bool paused = false, int? goal = 3}) =>
        weekReviewSections(
          WeekReview(weekStart: _monday, nutrition: _nutrition),
          unit: WeightUnit.kg,
          cardioTargetMinutes: 150,
          streak: WeekStreak(weeks: weeks, goal: goal, paused: paused),
        ).first.rows.lastOrNull;

    expect(row(1), isNull);
    expect(row(6, goal: null), isNull);
    expect(row(6), (label: 'Wochenziel in Folge', value: '6 Wochen'));
    expect(row(1, paused: true), (label: 'Wochenziel', value: 'Pause'));
    expect(row(6, paused: true), (
      label: 'Wochenziel in Folge',
      value: 'Pause · 6 Wochen',
    ));
  });

  test('Rekorde auf Zeit und Strecke nennen ihre Einheit (#1189)', () {
    final values = {
      RecordKind.maxLoad: '32 kg',
      RecordKind.maxDuration: '1:30 min',
      RecordKind.maxDistance: '32 m',
    };
    for (final MapEntry(key: kind, value: text) in values.entries) {
      final sections = weekReviewSections(
        WeekReview(
          weekStart: _monday,
          training: WeekReviewTraining(
            trainingDays: 1,
            weeklyGoal: null,
            workouts: 1,
            sets: 3,
            volumeKg: 0,
            previousVolumeKg: 0,
            volumeChangePercent: null,
            records: [
              (
                exerciseId: 'e',
                exerciseName: 'Kofferlauf',
                kind: kind,
                value: kind == RecordKind.maxDuration ? 90 : 32,
              ),
            ],
          ),
        ),
        unit: WeightUnit.kg,
        cardioTargetMinutes: 150,
      );
      expect(sections.first.rows.last.value, text);
    }
  });

  group('weekReviewStripStacked', () {
    // „Kalorien“ ist in Geist 12 pt 44,5 pt breit. Sheet-Inhalt bei 390 pt
    // Bildschirm: 390 − 2 × 8 Sheet-Rand − 14 − 2 Streifenrand = 358 pt.
    bool stacked(double width, {double scale = 1, bool interactive = true}) =>
        weekReviewStripStacked(
          width: width,
          labelWidth: 45,
          textScale: scale,
          interactive: interactive,
        );

    test('390-pt-Telefon: Beschriftung links, Spalten ≥ 44 pt', () {
      expect(stacked(358), isFalse);
      expect(stacked(358, scale: 1.5), isFalse);
    });

    test('über Textgröße 1,5 immer über der Zeile', () {
      expect(stacked(600, scale: 1.6), isTrue);
      expect(stacked(600, scale: 1.6, interactive: false), isTrue);
    });

    test('schmales Gerät: tippbare Spalten stapeln, die Karte nicht', () {
      expect(stacked(343), isTrue);
      expect(stacked(300, interactive: false), isFalse);
    });
  });

  test('Leitzahl Training behält ihre Kennung bei 1 und 3 Tagen', () {
    String idOf(int days) => weekReviewSections(
      WeekReview(
        weekStart: _monday,
        training: _training(trainingDays: days),
      ),
      unit: WeightUnit.kg,
      cardioTargetMinutes: 150,
    ).first.leads.single.id;

    expect(idOf(1), idOf(3));
  });
}
