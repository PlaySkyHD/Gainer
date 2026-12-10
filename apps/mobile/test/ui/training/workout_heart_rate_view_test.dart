// Puls im beendeten Krafttraining (#804): Abschnitt „Puls“, Kurzzeile je
// Übung und Pulsangabe je Satz, bei großer Schrift ohne Überlauf.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_block_card.dart';
import 'package:gainer_mobile/ui/features/training/workout_heart_rate_chart.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'training_test_support.dart';

final _start = DateTime.utc(2026, 10, 16, 18);
DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

/// 72 Werte zu 5 s (6 min), sonst 110 bpm. Bankdrücken Satz 1 bei 150 s:
/// Start 98 (50 s), Spitze 148 (155 s), 115 bei 210 s. Satz 2 bei 240 s:
/// Start 100 (220 s), Spitze 150 (245 s). Kniebeuge bei 280 s, 40 s nach
/// Satz 2: Spitze 160 (285 s), 125 bei 340 s.
WorkoutHeartRate _series() {
  final values = List.filled(72, 110);
  values[10] = 98;
  values[31] = 148;
  values[42] = 115;
  values[44] = 100;
  values[49] = 150;
  values[57] = 160;
  values[68] = 125;
  return WorkoutHeartRate(heartRateBpm: values, sensorName: 'Apple Watch');
}

List<WorkoutBlock> _blocks() => [
  WorkoutBlock(
    workoutExerciseId: 'bench',
    sourceExerciseId: 'bench-source',
    exerciseNameSnapshot: 'Bankdrücken',
    exerciseTypeSnapshot: ExerciseKind.strength,
    sets: [
      const LoggedSet(
        setId: 'b0',
        setType: SetType.warmup,
        weightKg: 40,
        repetitions: 10,
      ),
      LoggedSet(
        setId: 'b1',
        weightKg: 80,
        repetitions: 8,
        completedAtUtc: _at(150),
      ),
      LoggedSet(
        setId: 'b2',
        weightKg: 80,
        repetitions: 7,
        completedAtUtc: _at(240),
      ),
    ],
  ),
  WorkoutBlock(
    workoutExerciseId: 'squat',
    sourceExerciseId: 'squat-source',
    exerciseNameSnapshot: 'Kniebeuge',
    exerciseTypeSnapshot: ExerciseKind.strength,
    sets: [
      LoggedSet(
        setId: 'q1',
        weightKg: 100,
        repetitions: 5,
        completedAtUtc: _at(280),
      ),
    ],
  ),
];

/// Text ohne geschützte Leerzeichen.
String _plain(String text) => text.replaceAll('\u00A0', ' ');

/// Sichtbarer Text einer Satzangabe ohne das Herzsymbol davor.
String _setText(WidgetTester tester, Finder finder) => _plain(
  tester.widget<Text>(finder).textSpan!.toPlainText(includePlaceholders: false),
).trim();

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create();
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<String> seed(WidgetTester tester, {WorkoutHeartRate? heartRate}) =>
      tester
          .runAsync(() async {
            final workout = await harness.seedWorkout(
              title: 'Push',
              start: _start,
              blocks: _blocks(),
            );
            harness.now = _at(360);
            await harness.repository.finishWorkout(
              workout.workoutId,
              heartRate: (_) => heartRate,
            );
            return workout.workoutId;
          })
          .then((id) => id!);

  Future<void> pumpScreen(
    WidgetTester tester,
    String workoutId, {
    double textScale = 1,
    Size size = const Size(390, 844),
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: brightness,
        textScale: textScale,
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: workoutId,
        ),
      ),
    );
    await settle(tester);
  }

  Finder scrollable() => find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 120, scrollable: scrollable());
    await tester.pumpAndSettle();
    expect(finder, findsOneWidget);
  }

  testWidgets('zeigt Abschnitt, Kurzzeile und Satzangaben', (tester) async {
    final id = await seed(tester, heartRate: _series());
    await pumpScreen(tester, id);

    final section = find.byKey(const ValueKey('workout-heart-rate-section'));
    await reveal(tester, section);
    expect(find.text('Puls'), findsOneWidget);
    expect(find.byType(WorkoutHeartRateChart), findsOneWidget);
    expect(
      find.descendant(of: section, matching: find.text('160 bpm')),
      findsOneWidget,
    );
    expect(find.text('−34 bpm in 1 min'), findsOneWidget);
    expect(find.text('Gemessen mit Apple Watch · 5-s-Werte'), findsOneWidget);

    final bench = find.byKey(const ValueKey('exercise-heart-rate-bench'));
    await reveal(tester, bench);
    expect(
      _plain(tester.widget<Text>(bench).data!),
      'Ø Start 99 · Ø Spitze 149 · Ø Anstieg +50 · Ø Erholung −33',
    );

    final first = find.byKey(const ValueKey('set-heart-rate-b1'));
    await reveal(tester, first);
    expect(_setText(tester, first), '98→148 · +50 · −33');
    expect(
      _setText(tester, find.byKey(const ValueKey('set-heart-rate-b2'))),
      '100→150 · +50 · zu kurze Pause',
    );
    expect(
      find.descendant(
        of: first,
        matching: find.byIcon(CupertinoIcons.heart_fill),
      ),
      findsOneWidget,
    );
    // Der Aufwärmsatz ohne Satzzeit hat keine Angabe.
    expect(find.byKey(const ValueKey('set-heart-rate-b0')), findsNothing);

    final squat = find.byKey(const ValueKey('set-heart-rate-q1'));
    await reveal(tester, squat);
    expect(_setText(tester, squat), '110→160 · +50 · −35');
  });

  testWidgets('Satzmarken und Übungsbalken folgen den Satzzeiten', (
    tester,
  ) async {
    final id = await seed(tester, heartRate: _series());
    await pumpScreen(tester, id);
    await reveal(
      tester,
      find.byKey(const ValueKey('workout-heart-rate-exercise-bars')),
    );

    final chart = tester.widget<WorkoutHeartRateChart>(
      find.byType(WorkoutHeartRateChart),
    );
    expect(chart.marks.setSeconds, [150, 240, 280]);
    expect(chart.marks.exerciseSpans, [
      (startSeconds: 150, endSeconds: 240),
      (startSeconds: 280, endSeconds: 280),
    ]);
  });

  testWidgets('VoiceOver liest die Satzwerte, nicht die Kurve', (tester) async {
    final semantics = tester.ensureSemantics();
    final id = await seed(tester, heartRate: _series());
    await pumpScreen(tester, id);
    await reveal(tester, find.byKey(const ValueKey('set-heart-rate-b1')));

    expect(
      find.bySemanticsLabel(
        'Startpuls 98, Spitze 148, Anstieg 50, Erholung 33',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Startpuls 100, Spitze 150, Anstieg 50, Erholung: zu kurze Pause',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('ohne Pulsreihe fehlen Abschnitt, Kurzzeilen und Angaben', (
    tester,
  ) async {
    final id = await seed(tester);
    await pumpScreen(tester, id);
    await reveal(tester, find.text('Kniebeuge'));

    expect(
      find.byKey(const ValueKey('workout-heart-rate-section')),
      findsNothing,
    );
    expect(find.byType(WorkoutHeartRateChart), findsNothing);
    expect(find.textContaining('Ø Start'), findsNothing);
    expect(find.byIcon(CupertinoIcons.heart_fill), findsNothing);
  });

  testWidgets('im fortgesetzten Training keine Auswertung', (tester) async {
    final id = await seed(tester, heartRate: _series());
    await tester.runAsync(() => harness.repository.resumeWorkout(id));
    await pumpScreen(tester, id);
    await expandCompletedBlocks(tester);

    expect(
      find.byKey(const ValueKey('workout-heart-rate-section')),
      findsNothing,
    );
    expect(find.byIcon(CupertinoIcons.heart_fill), findsNothing);
  });

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(390, 844), 1.3),
    (const Size(390, 844), 2.0),
    (const Size(320, 568), 2.0),
  ]) {
    testWidgets('${size.width.toInt()} pt, Textgröße $scale läuft nicht über', (
      tester,
    ) async {
      final id = await seed(tester, heartRate: _series());
      await pumpScreen(tester, id, textScale: scale, size: size);
      // Die Satzangabe steht in eigener Zeile unter Gewicht × Wiederholungen.
      final firstSet = find.byKey(const ValueKey('set-heart-rate-b1'));
      await reveal(tester, firstSet);
      expect(
        tester.getTopLeft(firstSet).dy,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.byKey(const ValueKey('b1'))).dy,
        ),
      );
      await tester.drag(scrollable(), const Offset(0, 5000));
      await tester.pumpAndSettle();

      for (final finder in [
        find.byKey(const ValueKey('workout-heart-rate-section')),
        find.text('Gemessen mit Apple Watch · 5-s-Werte'),
        find.byKey(const ValueKey('exercise-heart-rate-bench')),
        find.byKey(const ValueKey('set-heart-rate-b1')),
        find.byKey(const ValueKey('set-heart-rate-b2')),
        find.byKey(const ValueKey('set-heart-rate-q1')),
      ]) {
        await reveal(tester, finder);
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final brightness in [Brightness.light, Brightness.dark]) {
    final name = brightness.name;
    testWidgets('Golden Abschnitt Puls $name', (tester) async {
      final id = await seed(tester, heartRate: _series());
      await pumpScreen(tester, id, brightness: brightness);
      final section = find.byKey(const ValueKey('workout-heart-rate-section'));
      await reveal(tester, section);

      await expectLater(
        section,
        matchesGoldenFile('goldens/workout_heart_rate_section_$name.png'),
      );
    }, tags: ['golden']);

    testWidgets('Golden Übung mit Pulswerten $name', (tester) async {
      final id = await seed(tester, heartRate: _series());
      await pumpScreen(tester, id, brightness: brightness);
      final card = find.byType(WorkoutBlockCard).first;
      await reveal(tester, find.byKey(const ValueKey('set-heart-rate-b2')));

      await expectLater(
        card,
        matchesGoldenFile('goldens/workout_heart_rate_block_$name.png'),
      );
    }, tags: ['golden']);
  }
}
