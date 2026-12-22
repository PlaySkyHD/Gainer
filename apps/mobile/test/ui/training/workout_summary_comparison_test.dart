import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/domain/models/training/training_statistics.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_cards.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

// Zusammenfassung (#1149): Vergleich mit dem letzten Mal, gebündelte
// Rekorde und Ausblick. Die Rechnung selbst prüft die gemeinsame Fixture.

const _names = {'bench': 'Bankdrücken', 'squat': 'Kniebeugen'};

WorkoutBlock _block(String id, List<LoggedSet> sets, String source) =>
    WorkoutBlock(
      workoutExerciseId: id,
      sourceExerciseId: source,
      exerciseNameSnapshot: _names[source]!,
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: sets,
    );

List<LoggedSet> _sets(String prefix, double kg, int reps, {int count = 3}) => [
  for (var i = 0; i < count; i++)
    LoggedSet(setId: '$prefix-$i', weightKg: kg, repetitions: reps),
];

ComparedSet _set(double kg, int reps) => ComparedSet(_result(kg, reps));

SetResult _result(double kg, int reps) => SetResult(
  set: LoggedSet(setId: 's-$kg-$reps', weightKg: kg, repetitions: reps),
  effectiveWeightKg: kg,
  repetitions: reps,
);

ExerciseComparison _comparison(
  ComparedSet now, [
  ComparedSet? before,
  ComparisonTrend? trend,
]) => ExerciseComparison(
  sourceExerciseId: 'bench',
  best: now,
  previous: before == null
      ? null
      : PreviousBest(
          workoutId: 'before',
          startedAtUtc: DateTime.utc(2026, 10, 10, 8),
          best: before,
        ),
  weightChangeKg: trend == null ? null : now.weightKg - before!.weightKg,
  repetitionsChange: trend == null
      ? null
      : now.repetitions - before!.repetitions,
  trend: trend,
);

/// Schalter, deren Lesen scheitert.
class _BrokenSettings extends FakeTrainingRestSettings {
  @override
  Future<StoredTrainingRestSettings> read() async =>
      throw StateError('nicht lesbar');
}

void main() {
  Future<void> pumpComparison(
    WidgetTester tester,
    ExerciseComparison comparison, {
    WeightUnit unit = WeightUnit.kg,
  }) => tester.pumpWidget(
    trainingTestApp(
      home: CupertinoPageScaffold(
        child: SummaryComparisonCard(
          comparisons: [comparison],
          nameOf: (id) => _names[id]!,
          unit: unit,
          startedAtUtc: DateTime.utc(2026, 10, 17, 8),
        ),
      ),
    ),
  );

  final cases = [
    (
      name: 'mehr Gewicht',
      comparison: _comparison(_set(130, 6), _set(125, 6), ComparisonTrend.up),
      unit: WeightUnit.kg,
      texts: ['130 kg × 6', 'zuletzt 125 kg × 6 · 10. Okt.', '↑ +5 kg'],
      spoken:
          'Bankdrücken, 130 Kilogramm mal 6, zuletzt 125 Kilogramm mal 6 am '
          '10. Oktober, 5 Kilogramm mehr',
    ),
    (
      name: 'Rückgang trotz mehr Gewicht',
      comparison: _comparison(_set(85, 4), _set(80, 8), ComparisonTrend.down),
      unit: WeightUnit.kg,
      texts: ['85 kg × 4', '↓ +5 kg · −4 Wdh.'],
      spoken:
          'Bankdrücken, 85 Kilogramm mal 4, zuletzt 80 Kilogramm mal 8 am '
          '10. Oktober, 5 Kilogramm mehr, 4 Wiederholungen weniger',
    ),
    (
      name: 'eine Wiederholung weniger',
      comparison: _comparison(_set(80, 7), _set(80, 8), ComparisonTrend.down),
      unit: WeightUnit.kg,
      texts: ['↓ −1 Wdh.'],
      spoken:
          'Bankdrücken, 80 Kilogramm mal 7, zuletzt 80 Kilogramm mal 8 am '
          '10. Oktober, 1 Wiederholung weniger',
    ),
    (
      name: 'gleich',
      comparison: _comparison(_set(80, 8), _set(80, 8), ComparisonTrend.same),
      unit: WeightUnit.kg,
      texts: ['= gleich'],
      spoken:
          'Bankdrücken, 80 Kilogramm mal 8, zuletzt 80 Kilogramm mal 8 am '
          '10. Oktober, gleich',
    ),
    (
      name: 'erstes Mal, ohne Gewicht nur Wiederholungen',
      comparison: _comparison(_set(0, 10)),
      unit: WeightUnit.kg,
      texts: ['10 Wdh.', 'erstes Mal'],
      spoken: 'Bankdrücken, 10 Wiederholungen, erstes Mal',
    ),
    (
      name: 'nicht vergleichbar ohne Änderung',
      comparison: _comparison(_set(80, 8), _set(20, 8)),
      unit: WeightUnit.kg,
      texts: ['80 kg × 8', 'zuletzt 20 kg × 8 · 10. Okt.'],
      spoken:
          'Bankdrücken, 80 Kilogramm mal 8, zuletzt 20 Kilogramm mal 8 am '
          '10. Oktober',
    ),
    (
      name: 'Pfund: Änderung passt zu den gezeigten Werten',
      comparison: _comparison(_set(102.5, 5), _set(100, 5), ComparisonTrend.up),
      unit: WeightUnit.lbs,
      texts: [
        '225,97 lbs × 5',
        'zuletzt 220,46 lbs × 5 · 10. Okt.',
        '↑ +5,51 lbs',
      ],
      spoken:
          'Bankdrücken, 225,97 Pfund mal 5, zuletzt 220,46 Pfund mal 5 am '
          '10. Oktober, 5,51 Pfund mehr',
    ),
  ];
  for (final item in cases) {
    testWidgets('Vergleich: ${item.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpComparison(tester, item.comparison, unit: item.unit);
      for (final text in item.texts) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // Eine Zeile ist ein Element; die Ansage enthält nichts Weiteres.
      expect(find.bySemanticsLabel(item.spoken), findsOneWidget);
      semantics.dispose();
    });
  }

  group('Zusammenfassung', () {
    late TrainingHarness harness;

    setUp(() async => harness = await TrainingHarness.create());
    tearDown(() => harness.dispose());

    /// Trainings davor und das beendete vom 17. Oktober; liefert dessen ID.
    Future<String> seed(
      WidgetTester tester, {
      required List<WorkoutBlock> now,
      List<(DateTime, List<WorkoutBlock>)> before = const [],
    }) async => (await tester.runAsync(() async {
      for (final (start, blocks) in before) {
        await harness.seedWorkout(
          title: 'Früher',
          start: start,
          end: start.add(const Duration(hours: 1)),
          blocks: blocks,
        );
      }
      final workout = await harness.seedWorkout(
        title: 'Heute',
        start: DateTime.utc(2026, 10, 17, 8),
        end: DateTime.utc(2026, 10, 17, 9),
        blocks: now,
      );
      return workout.workoutId;
    }))!;

    /// Bankdrücken mit 90 kg × 12 in allen Sätzen: „Gewicht erhöhen“.
    Future<String> seedIncrease(WidgetTester tester) => seed(
      tester,
      before: [
        for (final (index, (day, kg, reps)) in [
          (DateTime.utc(2026, 9, 22, 8), 85.0, 10),
          (DateTime.utc(2026, 9, 29, 8), 87.5, 10),
          (DateTime.utc(2026, 10, 6, 8), 87.5, 12),
        ].indexed)
          (day, [_block('old-$index', _sets('old-$index', kg, reps), 'bench')]),
      ],
      now: [
        _block('now', _sets('now', 90, 12), 'bench'),
        // Erst einmal trainiert: zu wenig Daten für einen Ausblick.
        _block('now-2', _sets('now-2', 100, 5), 'squat'),
      ],
    );

    Future<void> pump(
      WidgetTester tester,
      String workoutId, {
      TrainingRestSettingsSource? settings,
      Size size = const Size(390, 3000),
      double textScale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: WorkoutSummaryScreen(
            repository: harness.repository,
            workoutId: workoutId,
            restSettings: settings,
          ),
        ),
      );
      await settle(tester);
    }

    final outlook = find.byKey(const ValueKey('summary-outlook'));

    testWidgets('mehrere Rekorde einer Übung stehen in einer Karte', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final id = await seed(
        tester,
        before: [
          (
            DateTime.utc(2026, 10, 10, 8),
            [_block('old', _sets('old', 125, 6, count: 1), 'squat')],
          ),
        ],
        now: [
          _block('now', const [
            LoggedSet(setId: 'n1', weightKg: 130, repetitions: 6),
            LoggedSet(setId: 'n2', weightKg: 130, repetitions: 5),
          ], 'squat'),
        ],
      );
      await pump(tester, id);

      expect(find.byType(SummaryRecordCard), findsOneWidget);
      expect(find.text('Kniebeugen · neuer Rekord'), findsOneWidget);
      expect(
        find.text('Gewicht 130 kg · 1RM 156 kg · Volumen 1.430 kg'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Kniebeugen, neuer Rekord, Gewicht 130 Kilogramm, '
          '1RM 156 Kilogramm, Volumen 1.430 Kilogramm',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    // 10,25 kg × 9 sind genau 13,325 kg und 70,1 kg × 0,85 genau 59,585 kg,
    // als double liegen beide knapp darunter.
    testWidgets('Rekorde runden wie der Vergleich', (tester) async {
      final semantics = tester.ensureSemantics();
      final oneRepMax = epleyOneRepMaxKg(10.25, 9);
      const weight = 70.1 * 0.85;
      expect(ComparedSet(_result(10.25, 9)).estimatedOneRepMaxKg, 13.33);
      expect(ComparedSet(_result(weight, 1)).weightKg, 59.59);
      await tester.pumpWidget(
        trainingTestApp(
          home: CupertinoPageScaffold(
            child: SummaryRecordCard(
              name: 'Kniebeugen',
              records: [
                const NewRecord(
                  sourceExerciseId: 'squat',
                  kind: RecordKind.maxWeight,
                  value: weight,
                ),
                NewRecord(
                  sourceExerciseId: 'squat',
                  kind: RecordKind.estimatedOneRepMax,
                  value: oneRepMax,
                ),
              ],
              unit: WeightUnit.kg,
            ),
          ),
        ),
      );

      expect(find.text('Gewicht 59,59 kg · 1RM 13,33 kg'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Kniebeugen, neuer Rekord, Gewicht 59,59 Kilogramm, '
          '1RM 13,33 Kilogramm',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('ohne erfassten Satz fehlt der Vergleich', (tester) async {
      final id = await seed(tester, now: const []);
      await pump(tester, id);

      expect(find.byKey(const ValueKey('summary-done')), findsOneWidget);
      expect(find.byType(SummaryComparisonCard), findsNothing);
      expect(outlook, findsNothing);
    });

    testWidgets('Ausblick nennt die Empfehlung auch nach einer kurzen Nacht', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final id = await seedIncrease(tester);
      await tester.runAsync(() async {
        var next = 700;
        await BodyRepository(
          store: harness.store,
          clock: () => harness.now,
          ids: () => testId(next++),
        ).saveCheckIn(
          const DailyCheckInInput(
            localDate: '2026-10-17',
            weightKg: 80,
            sleepMinutes: 300,
          ),
        );
      });
      await pump(tester, id, settings: FakeTrainingRestSettings());

      expect(
        find.bySemanticsLabel(
          'Bankdrücken, 92,5 Kilogramm mal 6, Gewicht erhöhen',
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: outlook, matching: find.text('Kniebeugen')),
        findsNothing,
      );
      semantics.dispose();
    });

    testWidgets('ohne „Vorschläge als Vorwerte“ fehlt der Ausblick', (
      tester,
    ) async {
      final id = await seedIncrease(tester);
      final settings = FakeTrainingRestSettings();
      await settings.save(suggestionsAsPreviousValues: false);
      await pump(tester, id, settings: settings);

      expect(outlook, findsNothing);
      expect(find.byType(SummaryComparisonCard), findsOneWidget);
    });

    testWidgets('ein Fehler beim Ausblick lässt den Rest stehen', (
      tester,
    ) async {
      final id = await seedIncrease(tester);
      await pump(tester, id, settings: _BrokenSettings());

      expect(outlook, findsNothing);
      expect(find.byType(SummaryComparisonCard), findsOneWidget);
      expect(find.byType(SummaryRecordCard), findsWidgets);
      expect(find.byKey(const ValueKey('summary-done')), findsOneWidget);
    });

    // Knapp unter der Stapel-Schwelle, genau darauf und die größte Schrift.
    for (final scale in [1.3, 1.5, 2.0]) {
      testWidgets('320 pt mit Textgröße $scale: nichts läuft über', (
        tester,
      ) async {
        final id = await seedIncrease(tester);
        await pump(tester, id, size: const Size(320, 6000), textScale: scale);

        expect(tester.takeException(), isNull);
        final row = find.byKey(const ValueKey('summary-comparison-bench'));
        final name = tester.getRect(
          find.descendant(of: row, matching: find.text('Bankdrücken')),
        );
        final value = tester.getRect(
          find.descendant(of: row, matching: find.text('90 kg × 12')),
        );
        expect(
          value.top >= name.bottom,
          scale >= 1.5,
          reason: 'ab 1,5 steht der Wert unter dem Namen',
        );
        expect(outlook, findsOneWidget);
      });
    }
  });
}
