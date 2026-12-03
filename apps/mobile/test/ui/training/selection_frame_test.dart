import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_format.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';

import 'rest_timer_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

const _worlds = [
  ('Graphit', GainerColorWorlds.standard, Brightness.light),
  ('Graphit dunkel', GainerColorWorlds.standard, Brightness.dark),
  ('Mitternacht dunkel', GainerColorWorlds.mitternacht, Brightness.dark),
];

/// Fläche und Rahmen der Form um [finder].
({Color? fill, BoxBorder? frame}) _shape(WidgetTester tester, Finder finder) {
  final widget = tester.widget(
    find
        .descendant(
          of: finder,
          matching: find.byWidgetPredicate(
            (widget) => switch (widget) {
              Container(:final BoxDecoration foregroundDecoration) ||
              AnimatedContainer(
                :final BoxDecoration foregroundDecoration,
              ) => foregroundDecoration.border != null,
              _ => false,
            },
          ),
        )
        .first,
  );
  final (decoration, foreground) = switch (widget) {
    Container(:final decoration, :final foregroundDecoration) => (
      decoration,
      foregroundDecoration,
    ),
    AnimatedContainer(:final decoration, :final foregroundDecoration) => (
      decoration,
      foregroundDecoration,
    ),
    _ => (null, null),
  };
  return (
    fill: (decoration as BoxDecoration?)?.color,
    frame: (foreground! as BoxDecoration).border,
  );
}

/// Auswahl mit Rahmen (R5 D.7) in den „U“-Zeilen des Trainings: gewählte
/// Pausen-Schnellwahl und primärer Muskel tragen die Auswahlfläche mit dem
/// 1,5-pt-Rahmen statt einer Umkehrung.
void main() {
  for (final (name, world, brightness) in _worlds) {
    testWidgets('Pausen-Schnellwahl: gewählte Dauer mit Rahmen ($name)', (
      tester,
    ) {
      return runRestTimerTest((timers) async {
        final controller = timers.controllerFor();
        await controller.load();
        await tester.pumpWidget(
          trainingTestApp(
            world: world,
            brightness: brightness,
            home: Align(
              alignment: Alignment.bottomCenter,
              child: RestTimerSheet(controller: controller),
            ),
          ),
        );
        final selectedText = formatRestTimerCountdown(
          controller.state.baseDurationSeconds,
        );
        final chosen = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Timer auf $selectedText',
        );
        final text = find.descendant(
          of: chosen,
          matching: find.text(selectedText),
        );
        final colors = GainerDesign.colorsOf(tester.element(text));
        final shape = _shape(tester, chosen);
        expect(shape.fill, colors.selectionFill);
        expect(
          shape.frame,
          Border.all(
            color: colors.selectionFrame,
            width: GainerSelection.frameWidth,
          ),
        );
        final label = tester.widget<Text>(text);
        expect(label.style?.color, colors.primaryText);
        expect(label.style?.fontWeight, FontWeight.w600);
        expect(
          tester.getSemantics(chosen),
          matchesSemantics(
            label: 'Timer auf $selectedText',
            isButton: true,
            isSelected: true,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
      });
    });
  }

  for (final (name, world, brightness) in _worlds) {
    testWidgets('Muskelrolle Primär mit Auswahlform und Haken ($name)', (
      tester,
    ) async {
      final harness = await TrainingHarness.create();
      addTearDown(harness.dispose);
      final exercise = await tester.runAsync(
        () => harness.repository.createCustomExercise(
          CatalogExercise(
            id: harness.repository.newId(),
            name: 'Eigene Übung',
            exerciseType: ExerciseKind.strength,
            primaryMuscles: const [Muscle.chest],
            secondaryMuscles: const [Muscle.triceps],
            isBase: false,
          ),
        ),
      );
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          world: world,
          brightness: brightness,
          home: ExerciseEditorScreen(
            repository: harness.repository,
            exercise: exercise,
          ),
        ),
      );
      await settle(tester);
      final chest = find.byKey(const ValueKey('muscle-option-chest'));
      await scrollIntoView(tester, chest);
      final colors = GainerDesign.colorsOf(tester.element(chest));

      final primary = _shape(tester, chest);
      expect(primary.fill, colors.selectionFill);
      expect(
        primary.frame,
        Border.all(
          color: colors.selectionFrame,
          width: GainerSelection.frameWidth,
        ),
      );
      // Ohne Farbe erkennbar: Haken vor dem Namen, Rolle im Text.
      expect(
        find.descendant(
          of: chest,
          matching: find.byIcon(CupertinoIcons.checkmark_alt),
        ),
        findsOneWidget,
      );
      final triceps = find.byKey(const ValueKey('muscle-option-triceps'));
      final secondary = _shape(tester, triceps);
      expect(secondary.fill, colors.surface);
      expect(
        find.descendant(
          of: triceps,
          matching: find.byIcon(CupertinoIcons.checkmark_alt),
        ),
        findsNothing,
      );
    });
  }
}
