import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';

import '../core/kennung_finder.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

/// Semantik der Anzeigen und Kennungen im Training (Spec 4.3, 12.1 Punkt 3):
/// Restzeit als eine Zahl mit Bezeichnung, Kennungen in normaler
/// Schreibung, Ablauf als Wort.
void main() {
  Future<void> pumpBar(WidgetTester tester, RestTimerController controller) =>
      tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(controller: controller),
          ),
        ),
      );

  testWidgets('Pausenleiste: Restzeit als Button, Kennung normal', (tester) {
    return runRestTimerTest((fixture) async {
      final semantics = tester.ensureSemantics();
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.startShortcut(60);
      await pumpBar(tester, controller);
      await tester.pump();

      expect(
        find.bySemanticsLabel('Pausentimer 1:00, Timer öffnen'),
        findsOneWidget,
      );
      expect(findKennung('Pause · von 1:00'), findsOneWidget);
      // Keine Versalien für VoiceOver.
      expect(find.bySemanticsLabel(RegExp('PAUSE')), findsNothing);
      // Die Segmentskala wiederholt nur die Restzeit und schweigt.
      expect(find.bySemanticsLabel('Restpause'), findsNothing);
      semantics.dispose();
    });
  });

  testWidgets('Pausenleiste abgelaufen: „Pause vorbei“ als Wort', (tester) {
    return runRestTimerTest((fixture) async {
      final semantics = tester.ensureSemantics();
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.startShortcut(60);
      await advanceRestTimer(tester, fixture.clock, 70);
      await pumpBar(tester, controller);
      await tester.pump();

      expect(
        find.bySemanticsLabel('Pause vorbei, Timer öffnen'),
        findsOneWidget,
      );
      expect(findKennung('Pause vorbei'), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('Timer-Sheet: Countdown liest eine Zahl', (tester) {
    return runRestTimerTest((fixture) async {
      final semantics = tester.ensureSemantics();
      final controller = fixture.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );
      await tester.pump();

      expect(find.bySemanticsLabel('Pausenzeit 3:00'), findsOneWidget);
      expect(find.bySemanticsLabel('Pause starten'), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('Pausenleiste: „Als Nächstes“ als ein Element mit Einheit', (
    tester,
  ) {
    return runRestTimerTest((fixture) async {
      final semantics = tester.ensureSemantics();
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.startShortcut(60);
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(
              controller: controller,
              next: const RestTimerNextSet(
                name: 'Kniebeuge · Satz 2',
                values: '95 kg × 8',
                spokenValues: '95 Kilogramm mal 8',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.bySemanticsLabel(
          'Als Nächstes: Kniebeuge, Satz 2, 95 Kilogramm mal 8',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('ALS')), findsNothing);
      // Die Restzeit steht unter ihrem Kicker in normaler Schreibung.
      expect(findKennung('Pause · von 1:00'), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('aktive Übung: Kicker normal, Name als Überschrift', (
    tester,
  ) async {
    final harness = await TrainingHarness.create();
    addTearDown(harness.dispose);
    final active = ActiveWorkoutController(harness.repository);
    addTearDown(active.dispose);
    final semantics = tester.ensureSemantics();
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        WorkoutBlock(
          workoutExerciseId: 'bench',
          sourceExerciseId: 'bench-source',
          exerciseNameSnapshot: 'Bankdrücken',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: const [
            LoggedSet(setId: 'b1', weightKg: 75, repetitions: 8),
            LoggedSet(setId: 'b2'),
            LoggedSet(setId: 'b3'),
          ],
        ),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    expect(find.bySemanticsLabel('Satz 2 von 3'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('SATZ')), findsNothing);
    expect(
      tester.getSemantics(find.text('Bankdrücken')),
      matchesSemantics(label: 'Bankdrücken', isHeader: true),
    );
    await tester.pump(const Duration(seconds: 2));
    semantics.dispose();
  });
}
