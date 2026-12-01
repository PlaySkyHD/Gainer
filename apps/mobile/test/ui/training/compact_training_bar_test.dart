import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/compact_training_bar.dart';

import 'training_test_support.dart';

WorkoutBlock _block(String name, {required int sets, int done = 0}) =>
    WorkoutBlock(
      workoutExerciseId: 'block-$name',
      sourceExerciseId: 'source-$name',
      exerciseNameSnapshot: name,
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: [
        for (var i = 0; i < sets; i++)
          i < done
              ? LoggedSet(setId: '$name-$i', weightKg: 95, repetitions: 8)
              : LoggedSet(setId: '$name-$i'),
      ],
    );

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

  Future<void> pumpBar(
    WidgetTester tester,
    List<WorkoutBlock> blocks, {
    double textScale = 1,
  }) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Ganzkörper A',
        start: DateTime.utc(2026, 10, 17, 8),
        blocks: blocks,
      ),
    );
    await tester.runAsync(active.load);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: CompactTrainingBar(
                activeWorkout: active,
                repository: harness.repository,
                clock: () => DateTime.utc(2026, 10, 17, 8, 12, 5),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('nennt neben der Trainingszeit den nächsten offenen Satz', (
    tester,
  ) async {
    await pumpBar(tester, [
      _block('Kniebeuge', sets: 3, done: 3),
      _block('Bankdrücken', sets: 3, done: 1),
    ]);

    expect(find.text('Ganzkörper A'), findsOneWidget);
    expect(find.text('Bankdrücken · Satz 2 von 3'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Nächster Satz: Bankdrücken, Satz 2 von 3')),
      findsOneWidget,
    );
  });

  testWidgets('ohne offenen Satz nur Titel und Zeit', (tester) async {
    await pumpBar(tester, [_block('Kniebeuge', sets: 2, done: 2)]);

    expect(find.textContaining('Satz'), findsNothing);
    expect(find.text('Ganzkörper A'), findsOneWidget);
  });

  testWidgets('läuft bei Textgröße 2 nicht über', (tester) async {
    await pumpBar(tester, [
      _block('Bulgarische Split-Kniebeuge (Kurzhantel)', sets: 4, done: 1),
    ], textScale: 2);

    expect(tester.takeException(), isNull);
    expect(
      find.textContaining('Bulgarische Split-Kniebeuge (Kurzhantel)'),
      findsOneWidget,
    );
  });
}
