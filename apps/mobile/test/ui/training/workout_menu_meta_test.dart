import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_elapsed_text.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../core/real_fonts.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

/// Kopf des laufenden Trainings (R5 E #4): Startzeit und Notiz stehen im
/// Menü „…“ statt als Meta-Chips über den Übungen. Ein beendetes Training
/// behält die Chips für Start, Ende und Notiz.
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

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(labelled('Weitere Aktionen'));
    await settle(tester);
  }

  testWidgets('laufendes Training: keine Meta-Chips über den Übungen', (
    tester,
  ) async {
    final id = await startActiveWorkout(tester, harness, active);
    await pumpWorkoutFromHost(tester, harness, active, id);

    expect(find.byKey(const ValueKey('workout-meta-start')), findsNothing);
    expect(find.byKey(const ValueKey('workout-meta-notes')), findsNothing);
  });

  testWidgets('„Startzeit ändern“ im Menü öffnet den Zeitwähler', (
    tester,
  ) async {
    final id = await startActiveWorkout(tester, harness, active);
    await pumpWorkoutFromHost(tester, harness, active, id);

    await openMenu(tester);
    expect(find.text('Startzeit ändern'), findsOneWidget);
    expect(find.text('Notiz'), findsOneWidget);
    await tester.tap(find.text('Startzeit ändern'));
    await settle(tester);

    expect(find.text('Startzeit'), findsOneWidget);
    final picker = tester.widget<GainerDateRow>(
      find.byKey(const ValueKey('workout-time-clock')),
    );
    final local = DateTime.utc(2026, 10, 17, 8).toLocal();
    picker.onChanged!(
      DateTime(
        local.year,
        local.month,
        local.day,
        local.hour,
        local.minute,
      ).subtract(const Duration(minutes: 7)),
    );
    await tester.pump();
    await tester.tap(find.text('Fertig'));
    await settle(tester);

    final stored = await storedWorkout(tester, harness, id);
    expect(
      stored!.startedAtUtc,
      DateTime.utc(2026, 10, 17, 8).subtract(const Duration(minutes: 7)),
    );
  });

  testWidgets('„Notiz“ im Menü bearbeitet die Trainingsnotiz', (tester) async {
    final id = await startActiveWorkout(tester, harness, active);
    await pumpWorkoutFromHost(tester, harness, active, id);

    await openMenu(tester);
    await tester.tap(find.text('Notiz'));
    await settle(tester);
    await tester.enterText(find.byType(CupertinoTextField), 'Knie warm');
    await tester.tap(find.text('Fertig'));
    await settle(tester);

    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.notes, 'Knie warm');
    // Die Notiz bleibt sichtbar: als Zeile unter dem Titel.
    expect(
      find.byKey(const ValueKey('workout-meta-notes-preview')),
      findsOneWidget,
    );
  });

  testWidgets('beendetes Training: Chips für Start, Ende und Notiz', (
    tester,
  ) async {
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push',
        start: DateTime.utc(2026, 10, 16, 8),
        end: DateTime.utc(2026, 10, 16, 9),
      ),
    );
    await pumpWorkoutFromHost(tester, harness, active, workout!.workoutId);

    expect(find.byKey(const ValueKey('workout-meta-start')), findsOneWidget);
    expect(find.byKey(const ValueKey('workout-meta-end')), findsOneWidget);
    expect(find.byKey(const ValueKey('workout-meta-notes')), findsOneWidget);
    await openMenu(tester);
    expect(find.text('Startzeit ändern'), findsNothing);
  });

  // Überlauf auf 320 pt mit echten Schriften bei 2,0 und knapp unter der
  // Stapelschwelle des Menüs (1,5).
  group('Menü auf 320 pt', () {
    setUpAll(loadGainerFonts);

    for (final scale in [1.4, 2.0]) {
      testWidgets('ohne Überlauf bei $scale', (tester) async {
        final id = await startActiveWorkout(tester, harness, active);
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          trainingTestApp(
            textScale: scale,
            home: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => openWorkoutScreen(
                  context,
                  repository: harness.repository,
                  activeWorkout: active,
                  workoutId: id,
                ),
                child: const Text('Öffnen'),
              ),
            ),
          ),
        );
        await settle(tester);
        await tester.tap(find.text('Öffnen'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await openMenu(tester);

        final list = find
            .descendant(
              of: find.byType(SingleChildScrollView).last,
              matching: find.byType(Scrollable),
            )
            .first;
        for (final row in ['Startzeit ändern', 'Notiz']) {
          await tester.scrollUntilVisible(find.text(row), 80, scrollable: list);
          expect(find.text(row), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Trainingszeit im Kopf in Akzenttext (Mitternacht dunkel)', (
    tester,
  ) async {
    final id = await startActiveWorkout(tester, harness, active);
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: Brightness.dark,
        world: GainerColorWorlds.mitternacht,
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => openWorkoutScreen(
              context,
              repository: harness.repository,
              activeWorkout: active,
              workoutId: id,
            ),
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Öffnen'));
    await settle(tester);

    final time = find.descendant(
      of: find.byType(WorkoutElapsedText),
      matching: find.byType(Text),
    );
    final colors = GainerDesign.colorsOf(tester.element(time));
    expect(colors.accentText, isNot(colors.primaryText));
    expect(
      DefaultTextStyle.of(tester.element(time)).style.color,
      colors.accentText,
    );
  });
}
