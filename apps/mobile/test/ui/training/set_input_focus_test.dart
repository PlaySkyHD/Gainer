import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_rules.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';

import '../core/kennung_finder.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

/// Bankdrücken mit [sets] Sätzen; die ersten [done] sind mit 95 kg × 8
/// erfasst.
WorkoutBlock _bench({required int sets, int done = 0}) => WorkoutBlock(
  workoutExerciseId: 'bench',
  sourceExerciseId: 'bench-source',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: [
    for (var i = 0; i < sets; i++)
      i < done
          ? LoggedSet(setId: 'set-$i', weightKg: 95, repetitions: 8)
          : LoggedSet(setId: 'set-$i'),
  ],
);

/// Zahlenfeld [field] (0 = Kg, 1 = Wdh.) im Satz [set].
Finder _field(int set, int field) => find
    .descendant(
      of: find.byKey(ValueKey('set-$set')),
      matching: find.byType(CupertinoTextField),
    )
    .at(field);

FocusNode _focusOf(WidgetTester tester, Finder field) => tester
    .state<EditableTextState>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .widget
    .focusNode;

/// Tastatur sichtbar und mit Eingabeverbindung. Der Fokus allein genügt
/// nicht: Beim Neuaufbau des Feldes behält der Knoten ihn, die Verbindung
/// ist aber zu (#816).
void _expectKeyboardOpen(WidgetTester tester, Finder field) {
  expect(_focusOf(tester, field).hasFocus, isTrue, reason: 'Fokus');
  expect(tester.testTextInput.isVisible, isTrue, reason: 'Tastatur sichtbar');
  expect(
    tester.testTextInput.hasAnyClients,
    isTrue,
    reason: 'Eingabeverbindung',
  );
}

/// Satzmenü an der Nummer von Satz [label].
Finder _setMenu(String label) => find
    .byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == 'Satzmenü' &&
          (widget.properties.hint ?? '').startsWith('Satz $label:'),
    )
    .first;

/// Satzart-Eintrag „Dropsatz“ im offenen Satzmenü.
final _dropsetEntry = find.text('Dropsatz');

/// Ob die Satzzeile [set] als erfasst erscheint (Haken und Tönung).
bool _shownRecorded(WidgetTester tester, int set) =>
    tester.widget<SetRow>(find.byKey(ValueKey('set-$set'))).recorded;

/// Zeichnet Haptik über den Plattformkanal auf.
class _Haptics {
  _Haptics(WidgetTester tester) {
    const codec = JSONMethodCodec();
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      SystemChannels.platform.name,
      (message) async {
        final call = codec.decodeMethodCall(message);
        if (call.method == 'HapticFeedback.vibrate') {
          events.add(call.arguments as String);
        }
        return codec.encodeSuccessEnvelope(null);
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        SystemChannels.platform.name,
        null,
      ),
    );
  }

  final events = <String>[];

  /// Leichte Haptik von „Satz erfasst“.
  int get confirms =>
      events.where((event) => event == 'HapticFeedbackType.lightImpact').length;
}

/// Ansagen „Satz … erfasst“ seit dem letzten Abruf.
List<String> _recordedAnnouncements(WidgetTester tester) => [
  for (final announcement in tester.takeAnnouncements())
    if (announcement.message.endsWith('erfasst')) announcement.message,
];

void main() {
  late TrainingHarness harness;
  late RestTimerFixture fixture;
  late ActiveWorkoutController active;
  var disposed = false;

  /// Gibt Training und Timer frei. Ein laufender Pausentimer tickt sonst
  /// über das Testende hinaus.
  void disposeActive() {
    if (disposed) return;
    disposed = true;
    active.dispose();
    fixture.disposeControllers();
  }

  setUp(() async {
    harness = await TrainingHarness.create(personalData: true);
    fixture = RestTimerFixture();
    active = activeWorkoutWithTimers(harness, fixture);
    disposed = false;
  });

  tearDown(() async {
    disposeActive();
    await harness.dispose();
  });

  /// Lässt Bestätigungen auslaufen und gibt die Timer frei.
  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 2));
    disposeActive();
  }

  Future<String> open(
    WidgetTester tester,
    List<WorkoutBlock> blocks, {
    bool autoStart = false,
    bool showRir = false,
  }) async {
    await tester.runAsync(
      () => harness.repository.preferences.update(
        (v) => v.copyWith(autoStartRestTimer: autoStart, showRir: showRir),
      ),
    );
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: blocks,
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    return id;
  }

  /// Tippt ins Feld und gibt [text] ein, ohne das Feld zu verlassen.
  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.ensureVisible(field);
    await tester.tap(field);
    await settle(tester);
    await tester.enterText(field, text);
    await settle(tester);
  }

  /// Weitere Eingabe über die offene Verbindung, ohne das Feld neu zu
  /// fokussieren (anders als [WidgetTester.enterText]).
  Future<void> continueTyping(WidgetTester tester, String text) async {
    tester.testTextInput.enterText(text);
    await settle(tester);
  }

  /// Tippt eine Taste der Leiste über der Zahlentastatur.
  Future<void> accessory(WidgetTester tester, String label) async {
    final button = label == 'Fertig' ? find.text(label) : labelled(label);
    await tester.tap(button);
    await settle(tester);
  }

  /// Simuliert eine sichtbare Zahlentastatur, wie sie das Gerät über die
  /// Insets meldet.
  void showKeyboard(WidgetTester tester) {
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
  }

  group('Tastatur bleibt beim Vervollständigen', () {
    testWidgets('A: letzter Satz der Übung, „1“ dann „2“ ergibt 12', (
      tester,
    ) async {
      final id = await open(tester, [_bench(sets: 2, done: 1)]);

      await type(tester, _field(1, 0), '50');
      await type(tester, _field(1, 1), '1');

      _expectKeyboardOpen(tester, _field(1, 1));
      await continueTyping(tester, '12');
      _expectKeyboardOpen(tester, _field(1, 1));
      final stored = await storedWorkout(tester, harness, id);
      expect(stored!.exercises.single.sets[1].repetitions, 12);
      // Letzter Satz: Die Übung bleibt Jetzt-Karte bis zum Verlassen.
      expect(findKennung('Satz 2 von 2'), findsOneWidget);
      await accessory(tester, 'Fertig');
      expect(findKennung('Satz 2 von 2'), findsNothing);
      expect(_shownRecorded(tester, 1), isTrue);
      await finish(tester);
    });

    testWidgets('abgelaufene Pause: nach „1“ bleibt die Tastatur offen', (
      tester,
    ) async {
      await open(tester, [_bench(sets: 3, done: 1)]);
      // Der Timer läuft im echten Takt (gestartet in runAsync); die Uhr des
      // Fixtures springt über das Ende, der nächste Tick meldet den Ablauf.
      await tester.runAsync(() async {
        await active.restTimer!.startShortcut(60);
        fixture.clock.now = fixture.clock.now.add(const Duration(seconds: 61));
        await Future<void>.delayed(const Duration(milliseconds: 1100));
      });
      await settle(tester);
      expect(active.restTimer!.phase, RestTimerPhase.expired);

      await type(tester, _field(1, 0), '50');
      await type(tester, _field(1, 1), '1');

      _expectKeyboardOpen(tester, _field(1, 1));
      expect(active.restTimer!.phase, RestTimerPhase.expired);

      await accessory(tester, 'Weiter');
      _expectKeyboardOpen(tester, _field(2, 0));
      expect(active.restTimer!.phase, RestTimerPhase.ready);
      await finish(tester);
    });

    testWidgets('Kg „1“ bis „12,5“ bei eingetragenen Wdh.', (tester) async {
      final id = await open(tester, [_bench(sets: 2)]);

      await type(tester, _field(0, 1), '12');
      await type(tester, _field(0, 0), '1');
      _expectKeyboardOpen(tester, _field(0, 0));
      await continueTyping(tester, '12,');
      await continueTyping(tester, '12,5');

      _expectKeyboardOpen(tester, _field(0, 0));
      final stored = await storedWorkout(tester, harness, id);
      expect(stored!.exercises.single.sets[0].weightKg, 12.5);
      await finish(tester);
    });

    testWidgets('mit Autostart und RIR: „weiter“ startet die Pause, die '
        'Tastatur bleibt im RIR-Feld', (tester) async {
      await open(tester, [_bench(sets: 2)], autoStart: true, showRir: true);

      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '12');
      expect(active.restTimer!.phase, RestTimerPhase.ready);

      await accessory(tester, 'Weiter');

      expect(active.restTimer!.phase, RestTimerPhase.running);
      _expectKeyboardOpen(tester, _field(0, 2));
      await finish(tester);
    });
  });

  group('Erfassung erst beim Abschluss der Eingabe', () {
    testWidgets('„1“, „2“ und „weiter“: eine Rückmeldung mit 12, Haken '
        'gleichzeitig, danach die Pause', (tester) async {
      final haptics = _Haptics(tester);
      final id = await open(tester, [_bench(sets: 3)], autoStart: true);
      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '1');
      // Mit Autostart läuft nach „1“ noch keine Pause, die Tastatur bleibt.
      _expectKeyboardOpen(tester, _field(0, 1));
      expect(active.restTimer!.phase, RestTimerPhase.ready);
      await continueTyping(tester, '12');
      haptics.events.clear();

      expect(_recordedAnnouncements(tester), isEmpty);
      expect(_shownRecorded(tester, 0), isFalse);
      expect(active.restTimer!.phase, RestTimerPhase.ready);

      await accessory(tester, 'Weiter');

      expect(haptics.confirms, 1);
      expect(_recordedAnnouncements(tester), ['Bankdrücken: Satz 1 erfasst']);
      expect(_shownRecorded(tester, 0), isTrue);
      expect(active.restTimer!.phase, RestTimerPhase.running);
      expect(active.restTimer!.remainingSeconds, defaultNormalRestSeconds);
      final stored = await storedWorkout(tester, harness, id);
      expect(stored!.exercises.single.sets[0].repetitions, 12);
      // Das Verlassen von Satz 2 meldet nichts nach.
      await accessory(tester, 'Fertig');
      expect(haptics.confirms, 1);
      expect(_recordedAnnouncements(tester), isEmpty);
      await finish(tester);
    });

    testWidgets('während der Eingabe bleiben Kicker, Jetzt-Karte, Live '
        'Activity und Uhr beim aktuellen Satz', (tester) async {
      await open(tester, [_bench(sets: 3)]);
      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '8');

      expect(findKennung('Satz 1 von 3'), findsOneWidget);
      expect(active.pendingSetId, 'set-0');
      final held = nextOpenSet(
        active.active!,
        pendingSetId: active.pendingSetId,
      );
      expect(held!.position, 1);
      // Gespeichert ist der Satz schon vollständig.
      expect(
        isSetRecorded(
          active.active!.exercises.single.sets[0],
          ExerciseKind.strength,
        ),
        isTrue,
      );

      await accessory(tester, 'Weiter');

      expect(findKennung('Satz 2 von 3'), findsOneWidget);
      expect(active.pendingSetId, isNull);
      expect(nextOpenSet(active.active!)!.position, 2);
      await finish(tester);
    });

    testWidgets('Ziffer vor dem Verlassen gelöscht: keine Rückmeldung', (
      tester,
    ) async {
      final haptics = _Haptics(tester);
      await open(tester, [_bench(sets: 2)], autoStart: true);
      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '1');
      await continueTyping(tester, '');
      haptics.events.clear();
      tester.takeAnnouncements();

      await accessory(tester, 'Fertig');

      expect(haptics.confirms, 0);
      expect(_recordedAnnouncements(tester), isEmpty);
      expect(_shownRecorded(tester, 0), isFalse);
      expect(active.restTimer!.phase, RestTimerPhase.ready);
      expect(active.pendingSetId, isNull);
      await finish(tester);
    });

    testWidgets('App im Hintergrund: Satz erfasst, Pause läuft, Fokus '
        'bleibt nach der Rückkehr', (tester) async {
      await open(tester, [_bench(sets: 3)], autoStart: true);
      showKeyboard(tester);
      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '12');
      expect(active.restTimer!.phase, RestTimerPhase.ready);

      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await settle(tester);
      }

      expect(_recordedAnnouncements(tester), ['Bankdrücken: Satz 1 erfasst']);
      expect(active.restTimer!.phase, RestTimerPhase.running);
      expect(_focusOf(tester, _field(0, 1)).hasFocus, isTrue);

      for (final state in const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await settle(tester);
      }

      _expectKeyboardOpen(tester, _field(0, 1));
      expect(_shownRecorded(tester, 0), isTrue);
      await finish(tester);
    });

    testWidgets('Minimieren schließt die Eingabe mit Rückmeldung ab', (
      tester,
    ) async {
      await open(tester, [_bench(sets: 3)]);
      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '8');
      expect(_recordedAnnouncements(tester), isEmpty);

      await tester.tap(labelled('Minimieren'));
      await settle(tester);

      expect(_recordedAnnouncements(tester), ['Bankdrücken: Satz 1 erfasst']);
      expect(active.pendingSetId, isNull);
      expect(active.restSuggestedFor(active.active!.workoutId), isTrue);
      await finish(tester);
    });

    testWidgets('„Beenden“ mit laufender Eingabe meldet den Satz vor dem '
        'Trainingsende', (tester) async {
      final haptics = _Haptics(tester);
      await open(tester, [_bench(sets: 2, done: 1)]);
      await type(tester, _field(1, 0), '80');
      await type(tester, _field(1, 1), '8');
      expect(haptics.confirms, 0);

      await tester.tap(find.text('Beenden'));
      await settle(tester);

      final confirm = haptics.events.indexOf('HapticFeedbackType.lightImpact');
      final success = haptics.events.indexOf(
        'HapticFeedbackType.successNotification',
      );
      expect(confirm, isNonNegative, reason: 'Satz erfasst');
      expect(success, isNonNegative, reason: 'Training beendet');
      expect(confirm, lessThan(success));
      expect(haptics.confirms, 1);
      expect(_recordedAnnouncements(tester), ['Bankdrücken: Satz 2 erfasst']);
      expect(active.pendingSetId, isNull);
      await finish(tester);
    });

    testWidgets('„Beenden“ und „Weitertrainieren“: Satz erfasst, das Feld '
        'hat danach wieder den Fokus', (tester) async {
      await open(tester, [_bench(sets: 3)]);
      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '8');

      await tester.tap(find.text('Beenden'));
      await settle(tester);
      expect(_recordedAnnouncements(tester), ['Bankdrücken: Satz 1 erfasst']);
      await tester.tap(find.text('Weitertrainieren'));
      await settle(tester);

      expect(active.active?.isActive, isTrue);
      expect(_focusOf(tester, _field(0, 1)).hasFocus, isTrue);
      expect(_recordedAnnouncements(tester), isEmpty);
      await finish(tester);
    });

    group('Wert von außen in einem fokussierten Feld ohne Eingabe', () {
      /// Vortraining mit Bankdrücken 95 × 8 als Vorwert für beide Sätze.
      Future<void> seedPrevious(WidgetTester tester) => tester.runAsync(
        () => harness.seedWorkout(
          title: 'Vorher',
          start: DateTime.utc(2026, 10, 10, 8),
          end: DateTime.utc(2026, 10, 10, 9),
          blocks: [
            WorkoutBlock(
              workoutExerciseId: 'old-bench',
              sourceExerciseId: 'bench-source',
              exerciseNameSnapshot: 'Bankdrücken',
              exerciseTypeSnapshot: ExerciseKind.strength,
              sets: const [
                LoggedSet(setId: 'old-0', weightKg: 95, repetitions: 8),
                LoggedSet(setId: 'old-1', weightKg: 95, repetitions: 8),
              ],
            ),
          ],
        ),
      );

      Future<LoggedSet> storedSet(WidgetTester tester, String id) async =>
          (await storedWorkout(tester, harness, id))!.exercises.single.sets[1];

      testWidgets('„Mit Vorwerten beenden“ behält die Vorwerte', (
        tester,
      ) async {
        await seedPrevious(tester);
        final id = await open(tester, [_bench(sets: 2, done: 1)]);
        await tester.ensureVisible(_field(1, 1));
        await tester.tap(_field(1, 1));
        await settle(tester);

        await tester.tap(find.text('Beenden'));
        await settle(tester);
        await tester.tap(find.text('Mit Vorwerten beenden'));
        await settle(tester);

        final set = await storedSet(tester, id);
        expect(set.weightKg, 95);
        expect(set.repetitions, 8);
        await finish(tester);
      });

      testWidgets('„Satz erledigt“ der Uhr: Das Feld zeigt den Wert und '
          'überschreibt ihn beim Verlassen nicht', (tester) async {
        await seedPrevious(tester);
        final id = await open(tester, [_bench(sets: 2, done: 1)]);
        await tester.ensureVisible(_field(1, 1));
        await tester.tap(_field(1, 1));
        await settle(tester);

        await tester.runAsync(
          () => active.screenFor(id)!.applyPreviousValues('bench', 'set-1'),
        );
        await settle(tester);
        expect(_focusOf(tester, _field(1, 1)).hasFocus, isTrue);
        expect(
          tester.widget<CupertinoTextField>(_field(1, 1)).controller!.value,
          isA<TextEditingValue>()
              .having((v) => v.text, 'Text', '8')
              // Markiert wie nach einem Tipp ins Feld: „1“ ersetzt die 8.
              .having(
                (v) => v.selection,
                'Auswahl',
                const TextSelection(baseOffset: 0, extentOffset: 1),
              ),
        );

        await leaveSetField(tester);
        final set = await storedSet(tester, id);
        expect(set.weightKg, 95);
        expect(set.repetitions, 8);
        await finish(tester);
      });
    });

    // #1108: Das Satzmenü nahm dem Feld den Fokus, die Liste wurde höher und
    // federte am Ende zurück, und Flutter schloss das Menü beim Scrollen.
    group('Satzmenü bei laufender Eingabe', () {
      /// Öffnet das Training mit Satz 3 von 3 offen, fokussiert dessen Feld
      /// [field] bei offener Tastatur und tippt auf die Satznummer „3“.
      Future<String> openMenuWhileTyping(
        WidgetTester tester, {
        int field = 0,
        String? text,
      }) async {
        final id = await open(tester, [_bench(sets: 3, done: 2)]);
        showKeyboard(tester);
        if (text == null) {
          await tester.ensureVisible(_field(2, field));
          await tester.tap(_field(2, field));
          await settle(tester);
        } else {
          await type(tester, _field(2, field), text);
        }
        _expectKeyboardOpen(tester, _field(2, field));
        // Die Liste steht am Ende: Würde sie höher, federte sie zurück.
        final list = Scrollable.of(tester.element(_field(2, field))).position;
        list.jumpTo(list.maxScrollExtent);
        await settle(tester);
        expect(list.pixels, list.maxScrollExtent);
        await tester.tap(_setMenu('3'));
        await settle(tester);
        return id;
      }

      testWidgets('Menü am letzten Satz bleibt bei offener Tastatur offen', (
        tester,
      ) async {
        await openMenuWhileTyping(tester);

        expect(_dropsetEntry, findsOneWidget);
        _expectKeyboardOpen(tester, _field(2, 0));
        await finish(tester);
      });

      testWidgets('Eintrag beendet die Eingabe und wirkt auf den getippten '
          'Wert', (tester) async {
        final id = await openMenuWhileTyping(tester, field: 1, text: '8');

        await tester.tap(_dropsetEntry);
        await settle(tester);

        final set = (await storedWorkout(
          tester,
          harness,
          id,
        ))!.exercises.single.sets[2];
        expect(set.setType, SetType.dropset);
        expect(set.repetitions, 8);
        expect(_focusOf(tester, _field(2, 1)).hasFocus, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        await finish(tester);
      });

      testWidgets('Menü ohne Auswahl schließen lässt das Feld fokussiert', (
        tester,
      ) async {
        await openMenuWhileTyping(tester);

        await tester.tap(_setMenu('3'));
        await settle(tester);

        expect(_dropsetEntry, findsNothing);
        _expectKeyboardOpen(tester, _field(2, 0));
        await finish(tester);
      });
    });

    testWidgets('Abbau ohne Fokusverlust: keine Ansage, „Pause starten“ '
        'bleibt vorgeschlagen', (tester) async {
      final id = await open(tester, [_bench(sets: 3)]);
      await type(tester, _field(0, 0), '80');
      await type(tester, _field(0, 1), '8');
      expect(active.pendingSetId, 'set-0');
      expect(active.restSuggestedFor(id), isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);

      expect(_recordedAnnouncements(tester), isEmpty);
      expect(active.pendingSetId, isNull);
      expect(active.restSuggestedFor(id), isTrue);
      expect(active.restTimer!.nextKind, RestKind.normal);
      await finish(tester);
    });
  });

  group('Statusfeld schließt getippten Satz ab (#1137)', () {
    /// Statusfeld rechts in der Satzzeile [set].
    Finder status(int set) => find.descendant(
      of: find.byKey(ValueKey('set-$set')),
      matching: find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_SetStatus',
      ),
    );

    testWidgets('Kg und Wdh. getippt, Tipp aufs Statusfeld erfasst den Satz '
        'ohne Zeilenwechsel', (tester) async {
      final haptics = _Haptics(tester);
      final id = await open(tester, [_bench(sets: 3)], autoStart: true);
      await type(tester, _field(0, 0), '50');
      await type(tester, _field(0, 1), '8');
      expect(active.pendingSetId, 'set-0');
      haptics.events.clear();
      tester.takeAnnouncements();

      await tester.tap(status(0));
      await settle(tester);

      expect(active.pendingSetId, isNull);
      expect(_shownRecorded(tester, 0), isTrue);
      expect(_focusOf(tester, _field(0, 1)).hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(haptics.confirms, 1);
      expect(_recordedAnnouncements(tester), ['Bankdrücken: Satz 1 erfasst']);
      expect(active.restTimer!.phase, RestTimerPhase.running);
      final stored = await storedWorkout(tester, harness, id);
      expect(stored!.exercises.single.sets[0].weightKg, 50);
      expect(stored.exercises.single.sets[0].repetitions, 8);

      // Ein zweiter Tipp öffnet den Satz nicht wieder.
      await tester.tap(status(0));
      await settle(tester);
      expect(_shownRecorded(tester, 0), isTrue);
      expect(haptics.confirms, 1);
      await finish(tester);
    });

    testWidgets('optionales Zusatzgewicht: Platzhalter im leeren Kg-Feld '
        'hat Vorrang vor dem Abhaken', (tester) async {
      WorkoutBlock pullUps(LoggedSet set) => WorkoutBlock(
        workoutExerciseId: 'pull-ups',
        sourceExerciseId: 'pull-ups-source',
        exerciseNameSnapshot: 'Klimmzüge',
        exerciseTypeSnapshot: ExerciseKind.bodyweightLoaded,
        sets: [set],
      );
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Pull',
          start: DateTime.utc(2026, 10, 10, 8),
          end: DateTime.utc(2026, 10, 10, 9),
          blocks: [
            pullUps(
              const LoggedSet(setId: 'before-0', weightKg: 10, repetitions: 8),
            ),
          ],
        ),
      );
      final id = await open(tester, [pullUps(const LoggedSet(setId: 'set-0'))]);
      await type(tester, _field(0, 1), '10');
      expect(active.pendingSetId, 'set-0');

      await tester.tap(status(0));
      await settle(tester);

      expect(_shownRecorded(tester, 0), isTrue);
      final stored = await storedWorkout(tester, harness, id);
      expect(stored!.exercises.single.sets[0].weightKg, 10);
      expect(stored.exercises.single.sets[0].repetitions, 10);
      await finish(tester);
    });

    testWidgets('VoiceOver liest „Satz 1, abhaken“ nur bei vollständigem, '
        'getipptem Satz', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, [_bench(sets: 3)]);
      await type(tester, _field(0, 0), '50');
      expect(find.bySemanticsLabel('Satz 1, abhaken'), findsNothing);

      await type(tester, _field(0, 1), '8');
      expect(find.bySemanticsLabel('Satz 1, abhaken'), findsOneWidget);
      await finish(tester);
      semantics.dispose();
    });
  });
}
