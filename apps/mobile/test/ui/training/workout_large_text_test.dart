// Laufendes Training bei großer Schrift (Council R3/R4, Sol R3-6): wenig
// Platz vor dem ersten Satz. Die Aufwärmzeile steht einzeilig und gekürzt,
// der Übungsname wächst höchstens 1,5-fach, die Abstände werden knapper,
// und der aktuelle Satz samt „Notiz zum Satz“ steht auch auf 320 pt im
// ersten Bild. Gemessen mit den echten Schriften.
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import '../core/real_fonts.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

WorkoutBlock _squat(String id, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'squat-source',
  exerciseNameSnapshot: 'Kniebeuge',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

/// Der Aufwärmhinweis als Button „Aufwärmhinweis: …“.
final _hint = find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      (widget.properties.label?.startsWith('Aufwärmhinweis:') ?? false),
);

/// Sichtbarer Text des Aufwärmhinweises.
Finder get _hintText =>
    find.descendant(of: _hint, matching: find.byType(Text)).first;

/// Zeilenhöhe eines Textes mit [style] bei [scale].
double _lineHeight(TextStyle style, double scale) =>
    style.fontSize! * style.height! * scale;

void main() {
  setUpAll(loadGainerFonts);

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

  /// Früher Kniebeuge 95 × 8, 95 × 7, 95 × 8 (Aufwärmen 47,5 kg · 75 kg),
  /// jetzt drei offene Sätze.
  Future<void> pumpWorkout(
    WidgetTester tester, {
    required Size size,
    required double textScale,
  }) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Alt',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          _squat('old', const [
            LoggedSet(setId: 'o1', weightKg: 95, repetitions: 8),
            LoggedSet(setId: 'o2', weightKg: 95, repetitions: 7),
            LoggedSet(setId: 'o3', weightKg: 95, repetitions: 8),
          ]),
        ],
      ),
    );
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat('b1', const [
          LoggedSet(setId: 's1'),
          LoggedSet(setId: 's2'),
          LoggedSet(setId: 's3'),
        ]),
      ],
    );
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: id,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('bei Textgröße 1 bleibt der Aufwärmhinweis vollständig', (
    tester,
  ) async {
    await pumpWorkout(tester, size: const Size(393, 852), textScale: 1);

    expect(tester.widget<Text>(_hintText).data, 'Aufwärmen 47,5 kg · 75 kg');
  });

  for (final (size, scale) in [
    (const Size(393, 852), 1.3),
    (const Size(393, 852), 2.0),
    (const Size(320, 568), 1.3),
    (const Size(320, 568), 2.0),
  ]) {
    final label = '${size.width.toInt()} pt, Textgröße $scale';
    testWidgets('Aufwärmhinweis einzeilig und gekürzt ($label)', (
      tester,
    ) async {
      await pumpWorkout(tester, size: size, textScale: scale);

      final factor = scale > 1.5 ? 1.5 : scale;
      final text = tester.widget<Text>(_hintText);
      expect(text.maxLines, 1);
      // Eine Zeile, höchstens 1,5-fach wie die Satzzeilen.
      expect(
        tester.getRect(_hintText).height,
        lessThanOrEqualTo(_lineHeight(GainerTypography.meta, factor) + 0.5),
      );
      // Gekürzt wird zuerst die Einheit, dann das Wort: Die Gewichte
      // bleiben lesbar.
      expect(text.data, endsWith('47,5 · 75 kg'));
      // VoiceOver hört den vollständigen Hinweis.
      expect(
        tester.widget<Semantics>(_hint).properties.label,
        'Aufwärmhinweis: Aufwärmen 47,5 kg · 75 kg',
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('der Übungsname wächst höchstens 1,5-fach', (tester) async {
    await pumpWorkout(tester, size: const Size(393, 852), textScale: 2);

    expect(
      tester.getRect(find.text('Kniebeuge')).height,
      closeTo(_lineHeight(GainerTypography.titleLarge, 1.5), 0.5),
    );
  });

  testWidgets('bei 2,0 auf 320 pt stehen die Eingaben des aktuellen Satzes '
      'über den Pausentasten im ersten Bild', (tester) async {
    // Mit Pausentimer, damit unten die Pausentasten stehen wie im Training.
    final fixture = RestTimerFixture();
    addTearDown(fixture.disposeControllers);
    active.dispose();
    active = activeWorkoutWithTimers(harness, fixture);
    await pumpWorkout(tester, size: const Size(320, 568), textScale: 2);

    // Die zwei gestapelten Tasten sind höher als die Einzeltaste: die
    // Eingaben bleiben frei, „Notiz zum Satz“ erreicht man durch Scrollen.
    final field = tester.getRect(find.byType(CupertinoTextField).first);
    final pause = tester.getRect(
      find.byKey(const ValueKey('workout-rest-start-warmup')),
    );
    expect(field.top, greaterThan(0));
    expect(field.bottom, lessThanOrEqualTo(pause.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bei 2,0 auf 320 pt steht mit der Einzeltaste der aktuelle Satz '
      'samt „Notiz zum Satz“ über „Pause starten“ im ersten Bild', (
    tester,
  ) async {
    final fixture = RestTimerFixture();
    addTearDown(fixture.disposeControllers);
    active.dispose();
    active = activeWorkoutWithTimers(harness, fixture);
    await tester.runAsync(
      () => harness.repository.preferences.update(
        (v) => v.copyWith(restKindButtons: false),
      ),
    );
    await pumpWorkout(tester, size: const Size(320, 568), textScale: 2);

    final note = tester.getRect(find.byKey(const ValueKey('set-note-s1')));
    final pause = tester.getRect(
      find.byKey(const ValueKey('rest-timer-quick-start')),
    );
    expect(note.bottom, lessThanOrEqualTo(pause.top));
    expect(
      tester.getRect(find.byType(CupertinoTextField).first).top,
      greaterThan(0),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('knapp unter der Schwelle (1,29, 320 pt) bleibt der '
      'Aufwärmhinweis vollständig, nichts läuft über', (tester) async {
    await pumpWorkout(tester, size: const Size(320, 568), textScale: 1.29);

    final text = tester.widget<Text>(_hintText);
    expect(text.data, 'Aufwärmen 47,5 kg · 75 kg');
    expect(text.maxLines, isNull);
    expect(find.byKey(const ValueKey('set-note-s1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('„zuletzt 95 × 8“ wächst bei 2,0 bis zum 1,5-fachen', (
    tester,
  ) async {
    await pumpWorkout(tester, size: const Size(393, 852), textScale: 2);

    expect(
      tester.getRect(find.text('zuletzt 95 × 8')).height,
      closeTo(_lineHeight(GainerTypography.footnote, 1.5), 0.5),
    );
  });

  testWidgets('der Titel der Zusammenfassung bricht bei 2,0 auf 320 pt '
      'nicht mitten im Wort um', (tester) async {
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Ganzkörper A',
        start: DateTime.utc(2026, 10, 17, 8),
        end: DateTime.utc(2026, 10, 17, 9),
        blocks: [
          _squat('b1', const [
            LoggedSet(setId: 's1', weightKg: 95, repetitions: 8),
          ]),
        ],
      ),
    );
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: 2,
        home: WorkoutSummaryScreen(
          repository: harness.repository,
          workoutId: workout!.workoutId,
        ),
      ),
    );
    await settle(tester);

    const title = 'Stark gemacht!';
    final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
    final word = paragraph.getBoxesForSelection(
      TextSelection(
        baseOffset: title.indexOf('gemacht'),
        extentOffset: title.length,
      ),
    );
    // Alle Teile von „gemacht!“ stehen in einer Zeile.
    expect(word.map((box) => box.top).toSet(), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bei 2,0 auf 320 pt bricht der Vorschlag-Hinweis um, ohne '
      'Überlauf und ohne Satzzeilen zu überdecken (#897)', (tester) async {
    // Zwei frühere Einheiten zusätzlich: genug Daten für einen Vorschlag.
    for (final day in [26, 3]) {
      final start = day == 26
          ? DateTime.utc(2026, 9, day, 8)
          : DateTime.utc(2026, 10, day, 8);
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Früher',
          start: start,
          end: start.add(const Duration(hours: 1)),
          blocks: [
            _squat('old-$day', const [
              LoggedSet(setId: 'p1', weightKg: 92.5, repetitions: 8),
              LoggedSet(setId: 'p2', weightKg: 92.5, repetitions: 7),
            ]),
          ],
        ),
      );
    }
    await pumpWorkout(tester, size: const Size(320, 568), textScale: 2);

    final hint = find.byKey(const ValueKey('suggestion-hint'));
    expect(hint, findsOneWidget);
    final text = find.descendant(of: hint, matching: find.byType(Text));
    expect(tester.widget<Text>(text).maxLines, isNull);
    // Mehrzeilig, jede Zeile höchstens 1,5-fach wie die Satzzeilen.
    expect(
      tester.getRect(text).height,
      greaterThan(_lineHeight(GainerTypography.meta, 1.5) * 1.5),
    );
    expect(
      tester.getRect(hint).bottom,
      lessThanOrEqualTo(tester.getRect(_hint).top),
    );
    expect(tester.takeException(), isNull);
  });
}
