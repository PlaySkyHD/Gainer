// Notizen im laufenden Training sichtbar machen (Wunsch des Besitzers):
// Jede Übungskarte trägt neben „Satz hinzufügen“ die gleichrangige
// Zeilenaktion „Übungsnotiz“, eine vorhandene Übungsnotiz steht antippbar
// unter dem Namen. Der aktuelle Satz trägt direkt unter seiner Zeile die
// Zeilenaktion „Notiz zum Satz“, und das Satzmenü an der Satznummer ist als
// Menü erkennbar, wächst mit der Schrift und nennt „Notiz zum Satz“.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';
import 'package:gainer_mobile/ui/features/training/workout_block_card.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../core/real_fonts.dart';
import '../core/theme/palette_cases.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

WorkoutBlock _block(
  String id,
  String name, {
  String? notes,
  String? secondSetNotes,
}) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'src-$id',
  exerciseNameSnapshot: name,
  exerciseTypeSnapshot: ExerciseKind.strength,
  notes: notes,
  sets: [
    LoggedSet(setId: '$id-1'),
    LoggedSet(setId: '$id-2', notes: secondSetNotes),
  ],
);

/// Zeilenaktion „Notiz zum Satz“ unter dem Satz [setId].
Finder _setNoteAction(String setId) => find.byKey(ValueKey('set-note-$setId'));

/// Notiz-Symbol an der Satznummer eines Satzes mit Notiz.
const _noteBadge = ValueKey('set-note-badge');

/// Menüzeichen an der Satznummer.
Finder _caret(Finder menu) => find.descendant(
  of: menu,
  matching: find.byIcon(CupertinoIcons.chevron_down),
);

/// Zeilenaktion „Notiz“ der Übung [blockId].
Finder _noteAction(String blockId) =>
    find.byKey(ValueKey('workout-block-note-$blockId'));

/// Zeilenaktion „Satz hinzufügen“ der Übung [blockId].
Finder _addSet(String blockId) => find.descendant(
  of: find.ancestor(
    of: _noteAction(blockId),
    matching: find.byType(WorkoutBlockCard),
  ),
  matching: find.widgetWithText(GainerTextAction, 'Satz hinzufügen'),
);

/// Satzmenü an der Nummer von Satz [label] der ersten Übung.
Finder _setMenu(String label) => find
    .byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == 'Satzmenü' &&
          (widget.properties.hint ?? '').startsWith('Satz $label:'),
    )
    .first;

/// Textfeld des Notiz-Sheets; die Satzfelder des Trainings sind ebenfalls
/// Textfelder.
final _noteField = find.byWidgetPredicate(
  (widget) =>
      widget is CupertinoTextField &&
      (widget.placeholder ?? '').startsWith('Notiz'),
);

void main() {
  // Ob die Aktionen nebeneinander passen, hängt an echten Schriftbreiten.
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

  Future<String> seed(
    WidgetTester tester, {
    String? notes,
    String? secondSetNotes,
  }) => startActiveWorkout(
    tester,
    harness,
    active,
    blocks: [
      _block(
        'bench',
        'Bankdrücken',
        notes: notes,
        secondSetNotes: secondSetNotes,
      ),
    ],
  );

  Future<void> pumpWorkout(
    WidgetTester tester,
    String id, {
    double textScale = 1,
    Size size = const Size(393, 852),
  }) async {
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

  Future<void> saveNote(WidgetTester tester, String text) async {
    await tester.enterText(_noteField, text);
    await settle(tester);
    await tester.tap(find.text('Fertig'));
    await settle(tester);
  }

  testWidgets('„Übungsnotiz“ steht gleichrangig neben „Satz hinzufügen“ '
      'und öffnet die Notiz der Übung', (tester) async {
    final id = await seed(tester);
    await pumpWorkoutFromHost(tester, harness, active, id);
    await tester.ensureVisible(_noteAction('bench'));
    await settle(tester);

    final action = tester.widget<GainerTextAction>(_noteAction('bench'));
    expect(action.label, 'Übungsnotiz');
    expect(action.glyph, CupertinoIcons.text_bubble);
    // Auf 390 pt nebeneinander in derselben Zeile, „Übungsnotiz“ rechts.
    final add = tester.getRect(_addSet('bench'));
    final note = tester.getRect(_noteAction('bench'));
    expect(note.top, add.top);
    expect(note.left, greaterThan(add.right));
    expect(
      tester.getSemantics(_noteAction('bench')),
      isSemantics(label: 'Übungsnotiz', isButton: true, hasTapAction: true),
    );

    await tester.tap(_noteAction('bench'));
    await settle(tester);
    expect(find.text('Notiz zur Übung'), findsOneWidget);
    await saveNote(tester, 'Schulter zwickt');

    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.exercises.single.notes, 'Schulter zwickt');
    expect(find.text('Schulter zwickt'), findsOneWidget);
  });

  testWidgets('eine vorhandene Übungsnotiz steht antippbar unter dem Namen', (
    tester,
  ) async {
    final id = await seed(tester, notes: 'Griff eng');
    await pumpWorkoutFromHost(tester, harness, active, id);

    final name = tester.getRect(find.text('Bankdrücken'));
    final note = tester.getRect(find.text('Griff eng'));
    expect(note.top, greaterThanOrEqualTo(name.bottom));
    expect(
      tester.getSemantics(find.text('Griff eng')),
      isSemantics(
        label: 'Notiz zur Übung: Griff eng',
        isButton: true,
        hasTapAction: true,
      ),
    );

    await tester.tap(find.text('Griff eng'));
    await settle(tester);
    expect(find.text('Notiz zur Übung'), findsOneWidget);
    expect(
      tester.widget<CupertinoTextField>(_noteField).controller!.text,
      'Griff eng',
    );
    await saveNote(tester, 'Griff weit');

    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.exercises.single.notes, 'Griff weit');
  });

  testWidgets('das Satzmenü ist erkennbar und nennt „Notiz zum Satz“', (
    tester,
  ) async {
    final id = await seed(tester);
    await pumpWorkoutFromHost(tester, harness, active, id);

    // Ein dezenter Pfeil an der Nummer zeigt das Menü, VoiceOver nennt
    // seinen Inhalt.
    final menu = _setMenu('1');
    expect(
      tester.widget<Semantics>(menu).properties.hint,
      'Satz 1: Art, Notiz, Duplizieren, Entfernen',
    );
    expect(
      find.descendant(
        of: menu,
        matching: find.byIcon(CupertinoIcons.chevron_down),
      ),
      findsOneWidget,
    );
    // Nummer und Pfeil bilden eine Taste mittig unter „SATZ“, die
    // Trefferfläche ist mindestens 44 × 44 pt.
    final face = tester.getRect(
      find.descendant(
        of: menu,
        matching: find.byKey(const ValueKey('set-number-face')),
      ),
    );
    final row = tester.getRect(find.byType(SetRow).first);
    expect(face.center.dx, closeTo(row.left + SetGrid.sideWidth / 2, 0.5));
    expect(face.width, lessThanOrEqualTo(SetGrid.sideWidth));
    expect(
      tester.getRect(_caret(menu)).right,
      lessThanOrEqualTo(face.right),
      reason: 'Der Pfeil liegt in der Taste.',
    );
    final hit = tester.getSize(menu);
    expect(hit.width, greaterThanOrEqualTo(44));
    expect(hit.height, greaterThanOrEqualTo(44));

    await tester.tap(menu);
    await settle(tester);
    final entry = find.byKey(const ValueKey('set-menu-note'));
    expect(
      find.descendant(of: entry, matching: find.text('Notiz zum Satz')),
      findsOneWidget,
    );
    await tester.tap(entry);
    await settle(tester);
    await saveNote(tester, 'Letzte Wdh. mit Hilfe');

    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.exercises.single.sets.first.notes, 'Letzte Wdh. mit Hilfe');
  });

  testWidgets('„Notiz zum Satz“ steht direkt unter dem aktuellen Satz', (
    tester,
  ) async {
    final id = await seed(tester);
    await pumpWorkoutFromHost(tester, harness, active, id);

    // Nur der aktuelle (erste offene) Satz trägt die Aktion.
    expect(_setNoteAction('bench-1'), findsOneWidget);
    expect(_setNoteAction('bench-2'), findsNothing);
    final action = tester.widget<GainerTextAction>(_setNoteAction('bench-1'));
    expect(action.label, 'Notiz zum Satz');
    expect(action.glyph, CupertinoIcons.text_bubble);
    // Unter der Zeile von Satz 1, über Satz 2.
    final rect = tester.getRect(_setNoteAction('bench-1'));
    final firstField = tester.getRect(find.byType(CupertinoTextField).first);
    final secondRow = tester.getRect(find.byKey(const ValueKey('bench-2')));
    expect(rect.top, greaterThanOrEqualTo(firstField.bottom));
    expect(rect.bottom, lessThanOrEqualTo(secondRow.top));
    expect(rect.height, greaterThanOrEqualTo(44));
    expect(
      tester.getSemantics(_setNoteAction('bench-1')),
      isSemantics(label: 'Notiz zum Satz', isButton: true, hasTapAction: true),
    );

    await tester.tap(_setNoteAction('bench-1'));
    await settle(tester);
    expect(
      tester.widget<CupertinoTextField>(_noteField).placeholder,
      'Notiz zum Satz',
    );
    await saveNote(tester, 'Letzte Wdh. mit Hilfe');

    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.exercises.single.sets.first.notes, 'Letzte Wdh. mit Hilfe');
    // Mit Notiz steht die Notiz selbst unter der Zeile und öffnet sie; die
    // Aktion entfällt.
    expect(_setNoteAction('bench-1'), findsNothing);
    expect(find.text('Letzte Wdh. mit Hilfe'), findsOneWidget);
  });

  testWidgets('„Notiz zum Satz“ steht neben „zuletzt 95 × 8“', (tester) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push alt',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          WorkoutBlock(
            workoutExerciseId: 'old',
            sourceExerciseId: 'src-bench',
            exerciseNameSnapshot: 'Bankdrücken',
            exerciseTypeSnapshot: ExerciseKind.strength,
            sets: const [LoggedSet(setId: 'o1', weightKg: 95, repetitions: 8)],
          ),
        ],
      ),
    );
    final id = await seed(tester);
    await pumpWorkoutFromHost(tester, harness, active, id);

    final last = tester.getRect(find.text('zuletzt 95 × 8'));
    final action = tester.getRect(_setNoteAction('bench-1'));
    // Auf 393 pt in einer Zeile, die Aktion rechts daneben.
    expect(action.left, greaterThan(last.right));
    expect(action.center.dy, closeTo(last.center.dy, 1));
  });

  testWidgets('Sätze mit Notiz zeigen ein Notiz-Symbol an der Nummer', (
    tester,
  ) async {
    final id = await seed(tester, secondSetNotes: 'Griff eng');
    await pumpWorkoutFromHost(tester, harness, active, id);

    expect(
      find.descendant(of: _setMenu('2'), matching: find.byKey(_noteBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _setMenu('1'), matching: find.byKey(_noteBadge)),
      findsNothing,
    );
    expect(
      tester.widget<Semantics>(_setMenu('2')).properties.hint,
      'Satz 2: Art, Notiz, Duplizieren, Entfernen; mit Notiz',
    );
  });

  for (final (scale, factor) in [(1.3, 1.3), (2.0, 1.5)]) {
    testWidgets('das Menüzeichen wächst bei $scale mit der Schrift '
        '(höchstens 1,5-fach)', (tester) async {
      final id = await seed(tester);
      await pumpWorkout(tester, id);
      final base = tester.getSize(_caret(_setMenu('1'))).height;

      await pumpWorkout(tester, id, textScale: scale);
      final menu = _setMenu('1');
      expect(tester.getSize(_caret(menu)).height, closeTo(base * factor, 0.5));
      final hit = tester.getSize(menu);
      expect(hit.width, greaterThanOrEqualTo(44));
      expect(hit.height, greaterThanOrEqualTo(44));
      expect(tester.takeException(), isNull);
    });
  }

  test('Pfeil und Notiz-Symbol der Satznummer halten 3:1 auf Feld, Panel '
      'und erledigter Tönung', () {
    for (final (world, palette) in allPaletteCases()) {
      if (!palette.isPage) continue;
      final colors = palette.colors;
      for (final (name, under) in [
        ('elevatedSurface', colors.elevatedSurface),
        ('surface', colors.surface),
        ('doneTint', colors.doneTint),
      ]) {
        expect(
          contrastRatio(colors.secondaryText, under),
          greaterThanOrEqualTo(3),
          reason: 'Notiz-Symbol ${world.id} ${palette.name} $name',
        );
        expect(
          contrastRatio(colors.control, under),
          greaterThanOrEqualTo(3),
          reason: '${world.id} ${palette.name} $name',
        );
      }
    }
  });

  group('auf 320 pt mit echten Schriften', () {
    for (final scale in [1.3, 2.0]) {
      testWidgets('„Notiz zum Satz“, „Satz hinzufügen“ und „Übungsnotiz“ '
          'ohne Überlauf bei $scale', (tester) async {
        final id = await seed(tester, notes: 'Schulter zwickt');
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          trainingTestApp(
            textScale: scale,
            home: WorkoutScreen(
              repository: harness.repository,
              activeWorkout: active,
              workoutId: id,
            ),
          ),
        );
        await settle(tester);

        final scrollable = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final target in [
          _setNoteAction('bench-1'),
          find.text('Schulter zwickt'),
          _addSet('bench'),
          _noteAction('bench'),
        ]) {
          await tester.scrollUntilVisible(target, 80, scrollable: scrollable);
          await tester.pump();
          expect(target, findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        // Auf 320 pt passen beide ab 1,3 nicht nebeneinander: „Übungsnotiz“
        // steht darunter.
        final add = tester.getRect(_addSet('bench'));
        final note = tester.getRect(_noteAction('bench'));
        expect(note.top, greaterThanOrEqualTo(add.bottom), reason: '$add');
        expect(note.right, lessThanOrEqualTo(320));
        expect(
          tester.getRect(_setNoteAction('bench-1')).right,
          lessThanOrEqualTo(320),
        );
      });
    }
  });
}
