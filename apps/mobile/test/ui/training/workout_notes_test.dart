// Notizen im laufenden Training sichtbar machen (Wunsch des Besitzers):
// Jede Übungskarte trägt neben „Satz hinzufügen“ die gleichrangige
// Zeilenaktion „Notiz“, eine vorhandene Übungsnotiz steht antippbar unter
// dem Namen, und das Satzmenü an der Satznummer ist als Menü erkennbar und
// nennt „Notiz zum Satz“.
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

WorkoutBlock _block(String id, String name, {String? notes}) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'src-$id',
  exerciseNameSnapshot: name,
  exerciseTypeSnapshot: ExerciseKind.strength,
  notes: notes,
  sets: [
    LoggedSet(setId: '$id-1'),
    LoggedSet(setId: '$id-2'),
  ],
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

  Future<String> seed(WidgetTester tester, {String? notes}) =>
      startActiveWorkout(
        tester,
        harness,
        active,
        blocks: [_block('bench', 'Bankdrücken', notes: notes)],
      );

  Future<void> saveNote(WidgetTester tester, String text) async {
    await tester.enterText(_noteField, text);
    await settle(tester);
    await tester.tap(find.text('Fertig'));
    await settle(tester);
  }

  testWidgets('„Notiz“ steht gleichrangig neben „Satz hinzufügen“ und '
      'öffnet die Übungsnotiz', (tester) async {
    final id = await seed(tester);
    await pumpWorkoutFromHost(tester, harness, active, id);
    await tester.ensureVisible(_noteAction('bench'));
    await settle(tester);

    final action = tester.widget<GainerTextAction>(_noteAction('bench'));
    expect(action.label, 'Notiz');
    expect(action.glyph, CupertinoIcons.text_bubble);
    // Auf 390 pt nebeneinander in derselben Zeile, „Notiz“ rechts.
    final add = tester.getRect(_addSet('bench'));
    final note = tester.getRect(_noteAction('bench'));
    expect(note.top, add.top);
    expect(note.left, greaterThan(add.right));
    expect(
      tester.getSemantics(_noteAction('bench')),
      isSemantics(label: 'Notiz', isButton: true, hasTapAction: true),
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
    // Die Nummer bleibt unter „SATZ“ mittig, die Trefferfläche 44 pt.
    final number = tester.getCenter(
      find.descendant(of: menu, matching: find.text('1')),
    );
    final row = tester.getRect(find.byType(SetRow).first);
    expect(number.dx, closeTo(row.left + SetGrid.sideWidth / 2, 0.5));
    final hit = tester.getSize(menu);
    expect(hit.width, greaterThanOrEqualTo(44));
    expect(hit.height, greaterThanOrEqualTo(44));

    await tester.tap(menu);
    await settle(tester);
    expect(find.text('Notiz zum Satz'), findsOneWidget);
    await tester.tap(find.text('Notiz zum Satz'));
    await settle(tester);
    await saveNote(tester, 'Letzte Wdh. mit Hilfe');

    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.exercises.single.sets.first.notes, 'Letzte Wdh. mit Hilfe');
  });

  test('der Pfeil des Satzmenüs hält 3:1 auf Panel und erledigter Tönung', () {
    for (final (world, palette) in allPaletteCases()) {
      if (!palette.isPage) continue;
      final colors = palette.colors;
      for (final (name, under) in [
        ('surface', colors.surface),
        ('doneTint', colors.doneTint),
      ]) {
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
      testWidgets('„Satz hinzufügen“ und „Notiz“ ohne Überlauf bei $scale', (
        tester,
      ) async {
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
          find.text('Schulter zwickt'),
          _addSet('bench'),
          _noteAction('bench'),
        ]) {
          await tester.scrollUntilVisible(target, 80, scrollable: scrollable);
          await tester.pump();
          expect(target, findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        // Passen beide nicht nebeneinander, steht „Notiz“ darunter.
        final add = tester.getRect(_addSet('bench'));
        final note = tester.getRect(_noteAction('bench'));
        expect(
          note.top >= add.bottom || note.left >= add.right,
          isTrue,
          reason: '$add / $note',
        );
        expect(note.right, lessThanOrEqualTo(320));
      });
    }
  });
}
