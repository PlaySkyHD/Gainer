import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/compact_training_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';
import 'package:gainer_mobile/ui/features/training/training_home_view_model.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import '../core/kennung_finder.dart';
import 'rest_timer_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart' as flow;

/// Aktives Training mit Pausentimern aus dem Test-Fixture, so wie der
/// Übung mit einem leeren Satz. `strengthBlock` füllt Werte vor und wäre sofort vollständig.
WorkoutBlock _emptyBench() => WorkoutBlock(
  workoutExerciseId: 'bench',
  sourceExerciseId: 'bench-source',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: [const LoggedSet(setId: 'bench-set-0')],
);

/// Hängt einen leeren Satz an: Eine erledigte Übung wäre im laufenden
/// Training zugeklappt und hätte keine Felder.
WorkoutBlock _withOpenSet(WorkoutBlock block) => block.copyWith(
  sets: [
    ...block.sets,
    LoggedSet(setId: '${block.workoutExerciseId}-open'),
  ],
);

/// Alle Zahlenfelder der Seite in Lesereihenfolge (Kg, Wdh.).
Finder _field(int index) => find.byType(CupertinoTextField).at(index);

EditableTextState _editable(WidgetTester tester, int index) =>
    tester.state<EditableTextState>(
      find.descendant(of: _field(index), matching: find.byType(EditableText)),
    );

bool _hasFocus(WidgetTester tester, int index) =>
    _editable(tester, index).widget.focusNode.hasFocus;

String _text(WidgetTester tester, int index) =>
    _editable(tester, index).widget.controller.text;

/// Finder über das Semantics-Widget mit diesem Label.
Finder _labelled(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

/// Simuliert eine sichtbare Zahlentastatur, wie sie das Gerät über die Insets meldet.
void _showKeyboard(WidgetTester tester) {
  tester.view.viewInsets = const FakeViewPadding(bottom: 300);
  addTearDown(tester.view.resetViewInsets);
}

Finder _compactBar() => find.byKey(const ValueKey('compact-training-bar'));

void main() {
  late TrainingHarness harness;
  late RestTimerFixture fixture;
  late ActiveWorkoutController active;
  var activeDisposed = false;

  /// Gibt das Training einmal frei; Tests mit eigenem Lebenszyklus rufen es selbst.
  void disposeActive() {
    if (activeDisposed) return;
    activeDisposed = true;
    active.dispose();
  }

  setUp(() async {
    harness = await TrainingHarness.create(personalData: true);
    fixture = RestTimerFixture();
    active = activeWorkoutWithTimers(harness, fixture);
    activeDisposed = false;
  });

  tearDown(() async {
    disposeActive();
    fixture.disposeControllers();
    await harness.dispose();
  });

  Future<String> seedActive({List<WorkoutBlock> blocks = const []}) async {
    final workout = await harness.seedWorkout(
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 8),
      blocks: blocks,
    );
    await active.load();
    return workout.workoutId;
  }

  Future<void> pumpWorkout(WidgetTester tester, String workoutId) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: workoutId,
        ),
      ),
    );
    await settle(tester);
  }

  /// Startet den Pausentimer mit der Dauer [seconds].
  Future<RestTimerController> startTimer(int seconds) async {
    final timer = active.restTimer!;
    await timer.startShortcut(seconds);
    return timer;
  }

  testWidgets('Pausenleiste erscheint nur mit Pause, nicht im Bereitzustand', (
    tester,
  ) async {
    final id = await seedActive(
      blocks: [_withOpenSet(strengthBlock('Bankdrücken', 1, id: 'bench'))],
    );
    await pumpWorkout(tester, id);
    expect(active.restTimer!.phase, RestTimerPhase.ready);
    expect(find.byType(RestTimerBar), findsNothing);

    await startTimer(90);
    await settle(tester);
    expect(find.byType(RestTimerBar), findsOneWidget);

    await active.restTimer!.close();
    await settle(tester);
    expect(find.byType(RestTimerBar), findsNothing);
  });

  testWidgets('Schnellstart Aufwärmen legt keinen Satz an', (tester) async {
    final id = await seedActive(
      blocks: [_withOpenSet(strengthBlock('Bankdrücken', 1, id: 'bench'))],
    );
    await pumpWorkout(tester, id);
    final before = await flow.storedWorkout(tester, harness, id);
    unawaited(
      showRestTimerSheet(
        tester.element(find.byType(WorkoutScreen)),
        active.restTimer!,
      ),
    );
    await settle(tester);

    // Die Taste im Sheet, nicht die gleich beschriftete unten im Training.
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('rest-timer-quick-start-warmup')),
        matching: find.text('Aufwärmen · 2:00'),
      ),
    );
    await settle(tester);

    expect(active.restTimer!.phase, RestTimerPhase.running);
    expect(active.restTimer!.nextKind, RestKind.warmup);
    expect(active.restTimer!.remainingSeconds, 120);
    final after = await flow.storedWorkout(tester, harness, id);
    expect(
      after!.exercises.single.sets,
      hasLength(before!.exercises.single.sets.length),
    );
    await active.restTimer!.close();
    await settle(tester);
  });

  testWidgets('Timeransicht öffnen und schließen behält Fokus und Eingabe', (
    tester,
  ) async {
    final id = await seedActive(
      blocks: [_withOpenSet(strengthBlock('Bankdrücken', 1, id: 'bench'))],
    );
    await pumpWorkout(tester, id);
    await startTimer(180);
    await settle(tester);

    _showKeyboard(tester);
    await tester.tap(_field(0));
    await settle(tester);
    await tester.enterText(_field(0), '82,5');
    await settle(tester);
    expect(_hasFocus(tester, 0), isTrue);

    await tester.tap(find.byType(RestTimerBar));
    await settle(tester);
    expect(find.byType(RestTimerSheet), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(RestTimerSheet),
        matching: _labelled('Minimieren'),
      ),
    );
    await settle(tester);

    expect(find.byType(RestTimerSheet), findsNothing);
    expect(_hasFocus(tester, 0), isTrue);
    expect(_text(tester, 0), '82,5');
    // Minimieren lässt die Pause laufen.
    expect(active.restTimer!.phase, RestTimerPhase.running);
    await active.restTimer!.close();
    await settle(tester);
  });

  testWidgets('„+15 s“ in der Leiste verlängert und behält Fokus und Eingabe', (
    tester,
  ) async {
    final id = await seedActive(
      blocks: [_withOpenSet(strengthBlock('Bankdrücken', 1, id: 'bench'))],
    );
    await pumpWorkout(tester, id);
    final timer = await startTimer(90);
    await settle(tester);

    _showKeyboard(tester);
    await tester.tap(_field(0));
    await settle(tester);
    await tester.enterText(_field(0), '82,5');
    await settle(tester);
    // Leiste über der Zahlentastatur, Zahlenleiste darunter.
    expect(find.byType(GainerNumericAccessoryBar), findsOneWidget);

    await tester.tap(_labelled('15 Sekunden mehr'));
    await settle(tester);

    expect(timer.remainingSeconds, 105);
    expect(timer.phase, RestTimerPhase.running);
    expect(find.byType(RestTimerSheet), findsNothing);
    expect(_hasFocus(tester, 0), isTrue);
    expect(_text(tester, 0), '82,5');
    expect(tester.takeException(), isNull);
    await timer.close();
    await settle(tester);
  });

  testWidgets('Timer ohne sichtbare Tastatur: nach Schließen kein Fokus', (
    tester,
  ) async {
    final id = await seedActive(
      blocks: [_withOpenSet(strengthBlock('Bankdrücken', 1, id: 'bench'))],
    );
    await pumpWorkout(tester, id);
    await startTimer(180);
    await settle(tester);

    await tester.tap(_field(0));
    await settle(tester);
    expect(_hasFocus(tester, 0), isTrue);

    await tester.tap(find.byType(RestTimerBar));
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(RestTimerSheet),
        matching: _labelled('Minimieren'),
      ),
    );
    await settle(tester);

    expect(find.byType(RestTimerSheet), findsNothing);
    expect(_hasFocus(tester, 0), isFalse);
    await active.restTimer!.close();
    await settle(tester);
  });

  /// Sperren und über die Live Activity zurückkehren. iOS blendet die Tastatur
  /// beim Sperren aus und meldet sie erst nach `resumed` wieder.
  Future<void> lockAndReturn(WidgetTester tester) async {
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.view.viewInsets = FakeViewPadding.zero;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
  }

  testWidgets('Rückkehr mit vorher offener Tastatur behält den Fokus', (
    tester,
  ) async {
    final id = await seedActive(
      blocks: [_withOpenSet(strengthBlock('Bankdrücken', 1, id: 'bench'))],
    );
    await pumpWorkout(tester, id);
    await startTimer(180);
    _showKeyboard(tester);
    await settle(tester);
    await tester.tap(_field(0));
    await settle(tester);
    expect(_hasFocus(tester, 0), isTrue);

    await lockAndReturn(tester);

    // Das Feld behält den Fokus, also schließt „Tastatur ausblenden“ die
    // Tastatur, die iOS gleich wieder einblendet.
    expect(_hasFocus(tester, 0), isTrue);
    expect(find.byType(GainerNumericAccessoryBar), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await settle(tester);
    await tester.tap(_labelled('Tastatur ausblenden'));
    await settle(tester);
    expect(_hasFocus(tester, 0), isFalse);
    disposeActive();
  });

  testWidgets('Rückkehr ohne vorher offene Tastatur nimmt den Fokus', (
    tester,
  ) async {
    final id = await seedActive(
      blocks: [_withOpenSet(strengthBlock('Bankdrücken', 1, id: 'bench'))],
    );
    await pumpWorkout(tester, id);
    await tester.tap(_field(0));
    await settle(tester);
    expect(_hasFocus(tester, 0), isTrue);

    await lockAndReturn(tester);

    expect(_hasFocus(tester, 0), isFalse);
    disposeActive();
  });

  testWidgets(
    'Weiter: das neu fokussierte Satzfeld liegt oberhalb der Leisten',
    (tester) async {
      final id = await seedActive(
        blocks: [_withOpenSet(strengthBlock('Bankdrücken', 8, id: 'bench'))],
      );
      await pumpWorkout(tester, id);
      await startTimer(180);
      _showKeyboard(tester);
      await settle(tester);

      await tester.tap(_field(0));
      await settle(tester);
      for (var step = 0; step < 9; step++) {
        await tester.tap(_labelled('Weiter'));
        await settle(tester);
      }

      expect(_hasFocus(tester, 9), isTrue);
      final field = tester.getRect(_field(9));
      final bars = tester.getRect(find.byType(RestTimerBar));
      final accessory = tester.getRect(find.byType(GainerNumericAccessoryBar));
      expect(field.bottom, lessThanOrEqualTo(bars.top));
      expect(field.bottom, lessThanOrEqualTo(accessory.top));
      expect(field.top, greaterThanOrEqualTo(0));
      disposeActive();
    },
  );

  testWidgets(
    'abgelaufener Timer zeigt „Pause vorbei“, bis der Satz vollständig ist',
    (tester) async {
      final id = await seedActive(blocks: [_emptyBench()]);
      await pumpWorkout(tester, id);
      await startTimer(60);
      await advanceRestTimer(tester, fixture.clock, 61);
      await settle(tester);
      expect(active.restTimer!.phase, RestTimerPhase.expired);
      expect(findKennung(restTimerExpiredText), findsOneWidget);

      await tester.tap(_field(0));
      await settle(tester);
      await tester.enterText(_field(0), '80');
      await settle(tester);
      expect(findKennung(restTimerExpiredText), findsOneWidget);
      expect(active.restTimer!.phase, RestTimerPhase.expired);

      await tester.tap(_field(1));
      await settle(tester);
      await tester.enterText(_field(1), '8');
      await settle(tester);
      // Während der Eingabe gilt der Satz noch nicht als erfasst.
      expect(active.restTimer!.phase, RestTimerPhase.expired);

      await leaveSetField(tester);
      expect(findKennung(restTimerExpiredText), findsNothing);
      expect(active.restTimer!.phase, RestTimerPhase.ready);
    },
  );

  testWidgets('Mini-Leiste zeigt und sagt „Pause vorbei“ nach Ablauf', (
    tester,
  ) async {
    await seedActive(blocks: [_emptyBench()]);
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: Column(
          children: [
            const Spacer(),
            CompactTrainingBar(
              activeWorkout: active,
              repository: harness.repository,
              clock: () => DateTime.utc(2026, 10, 17, 8, 20),
            ),
          ],
        ),
      ),
    );
    await settle(tester);
    await startTimer(60);
    await settle(tester);
    expect(
      find.descendant(of: _compactBar(), matching: find.text('1:00')),
      findsOneWidget,
    );
    tester.takeAnnouncements();

    await advanceRestTimer(tester, fixture.clock, 61);
    await settle(tester);
    expect(active.restTimer!.phase, RestTimerPhase.expired);
    expect(
      find.descendant(of: _compactBar(), matching: find.text('0:00')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _compactBar(),
        matching: findKennung(restTimerExpiredText),
      ),
      findsOneWidget,
    );
    expect(
      tester.takeAnnouncements().map((a) => a.message),
      contains(restTimerExpiredText),
    );
  });

  testWidgets(
    'minimieren mit laufendem Timer: Controller lebt, Leiste zeigt dieselbe Restzeit',
    (tester) async {
      final id = await seedActive();
      final host = Builder(
        builder: (context) => Center(
          child: CupertinoButton(
            onPressed: () => openWorkoutScreen(
              context,
              repository: harness.repository,
              activeWorkout: active,
              workoutId: id,
            ),
            child: const Text('Öffnen'),
          ),
        ),
      );
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: Column(
            children: [
              Expanded(child: host),
              CompactTrainingBar(
                activeWorkout: active,
                repository: harness.repository,
              ),
            ],
          ),
        ),
      );
      await settle(tester);
      final timer = await startTimer(180);

      await tester.tap(find.text('Öffnen'));
      await settle(tester);
      await advanceRestTimer(tester, fixture.clock, 30);
      await settle(tester);
      await tester.tap(find.byIcon(CupertinoIcons.chevron_down));
      await settle(tester);

      expect(identical(active.restTimer, timer), isTrue);
      expect(timer.phase, RestTimerPhase.running);
      expect(
        find.descendant(of: _compactBar(), matching: find.text('2:30')),
        findsOneWidget,
      );

      await tester.tap(_compactBar());
      await settle(tester);

      expect(identical(active.restTimer, timer), isTrue);
      expect(find.text('2:30'), findsOneWidget);
      disposeActive();
    },
  );

  testWidgets('Training löschen aus dem Menü beendet den Pausentimer', (
    tester,
  ) async {
    final id = await seedActive();
    final timer = await startTimer(120);
    await pumpWorkout(tester, id);

    await tester.tap(_labelled('Weitere Aktionen'));
    await settle(tester);
    await tester.ensureVisible(find.text('Training löschen'));
    await settle(tester);
    await tester.tap(find.text('Training löschen'));
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(GainerStackedDialog<bool>),
        matching: find.text('Löschen'),
      ),
    );
    await settle(tester);

    expect(active.restTimer, isNull);
    expect(timer.phase, RestTimerPhase.ready);
    expect(fixture.notifications.cancelCount, greaterThan(0));
  });

  test('Beenden beendet den Pausentimer', () async {
    final id = await seedActive();
    final timer = await startTimer(120);
    harness.now = DateTime.utc(2026, 10, 17, 9);
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: active,
      workoutId: id,
    );
    await model.load();

    final outcome = await model.requestFinish();

    expect(outcome, WorkoutFinishOutcome.finished);
    expect(active.restTimer, isNull);
    expect(timer.phase, RestTimerPhase.ready);
    expect(fixture.notifications.cancelCount, greaterThan(0));
    model.dispose();
  });

  test('Löschen im Tagebuch beendet den Pausentimer', () async {
    final id = await seedActive();
    final timer = await startTimer(120);
    final home = TrainingHomeViewModel(
      repository: harness.repository,
      activeWorkout: active,
    );
    await home.loadDiary();

    await home.deleteWorkout(id);

    expect(active.restTimer, isNull);
    expect(timer.phase, RestTimerPhase.ready);
    expect(fixture.notifications.cancelCount, greaterThan(0));
    home.dispose();
  });

  test('Kontowechsel: Dispose des Kontos entsorgt den Pausentimer', () async {
    await seedActive();
    final timer = await startTimer(120);

    disposeActive();
    await Future<void>.delayed(Duration.zero);

    expect(active.restTimer, isNull);
    expect(fixture.notifications.cancelCount, greaterThan(0));
    final before = timer.state;
    await timer.stop();
    expect(identical(timer.state, before), isTrue);
  });

  testWidgets('Menü: Wiederholen nur bei beendetem Training', (tester) async {
    final historic = await harness.seedWorkout(
      title: 'Legs 2',
      start: DateTime.utc(2026, 10, 15, 18),
      end: DateTime.utc(2026, 10, 15, 19),
    );
    await active.load();
    await pumpWorkout(tester, historic.workoutId);

    await tester.tap(_labelled('Weitere Aktionen'));
    await settle(tester);

    expect(find.text('Training wiederholen'), findsOneWidget);
    expect(find.text('Als Trainingsplan speichern'), findsOneWidget);
  });

  testWidgets('Menü: aktives Training bietet kein Wiederholen', (tester) async {
    final id = await seedActive();
    await pumpWorkout(tester, id);

    await tester.tap(_labelled('Weitere Aktionen'));
    await settle(tester);

    expect(find.text('Training wiederholen'), findsNothing);
    expect(find.text('Als Trainingsplan speichern'), findsOneWidget);
    expect(find.textContaining('Gewichtseinheit'), findsOneWidget);
    expect(find.text('RIR anzeigen'), findsOneWidget);
  });

  group('Pausentasten unten', () {
    Finder normal() => find.byKey(const ValueKey('workout-rest-start-normal'));
    Finder warmup() => find.byKey(const ValueKey('workout-rest-start-warmup'));
    Finder single() => find.byKey(const ValueKey('rest-timer-quick-start'));

    GainerPillVariant variant(WidgetTester tester, Finder finder) =>
        tester.widget<GainerPillButton>(finder).variant;

    WorkoutBlock twoEmptySets() => WorkoutBlock(
      workoutExerciseId: 'bench',
      sourceExerciseId: 'bench-source',
      exerciseNameSnapshot: 'Bankdrücken',
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: [
        const LoggedSet(setId: 'bench-set-0'),
        const LoggedSet(setId: 'bench-set-1'),
      ],
    );

    Future<void> recordSet(WidgetTester tester) async {
      await tester.tap(_field(0));
      await settle(tester);
      await tester.enterText(_field(0), '80');
      await settle(tester);
      await tester.tap(_field(1));
      await settle(tester);
      await tester.enterText(_field(1), '8');
      await settle(tester);
      // „Weiter“ schließt die Eingabe ab und hält die Tastatur offen.
      await tester.tap(_labelled('Weiter'));
      await settle(tester);
    }

    testWidgets('nach einem erfassten Satz ist Normal gefüllt und über der '
        'Zahlenleiste, nach der Pause wieder ruhig', (tester) async {
      final id = await seedActive(blocks: [twoEmptySets()]);
      await pumpWorkout(tester, id);

      // Vor dem ersten Satz ist die Pause nicht die Aktion des Moments.
      expect(find.text('Aufwärmen · 2:00'), findsOneWidget);
      expect(find.text('Normal · 3:00'), findsOneWidget);
      expect(single(), findsNothing);
      expect(variant(tester, normal()), GainerPillVariant.tonal);
      expect(variant(tester, warmup()), GainerPillVariant.tonal);

      _showKeyboard(tester);
      await recordSet(tester);

      // Satz erfasst, Tastatur noch offen: ein Tipp startet die Pause.
      expect(find.byType(GainerNumericAccessoryBar), findsOneWidget);
      expect(normal().hitTestable(), findsOneWidget);
      expect(warmup().hitTestable(), findsOneWidget);
      expect(variant(tester, normal()), GainerPillVariant.filled);
      expect(variant(tester, warmup()), GainerPillVariant.tonal);
      final accessory = tester.getRect(find.byType(GainerNumericAccessoryBar));
      expect(tester.getRect(normal()).bottom, lessThanOrEqualTo(accessory.top));

      await tester.tap(normal());
      await settle(tester);
      expect(active.restTimer!.phase, RestTimerPhase.running);
      expect(active.restTimer!.remainingSeconds, 180);
      expect(normal(), findsNothing);

      await active.restTimer!.close();
      await settle(tester);
      tester.view.resetViewInsets();
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      // Kein neuer Satz seit der Pause: wieder ruhig.
      expect(variant(tester, normal()), GainerPillVariant.tonal);
      disposeActive();
    });

    testWidgets('Aufwärmen startet die Aufwärmvorgabe und wird vorgewählt', (
      tester,
    ) async {
      final id = await seedActive(blocks: [twoEmptySets()]);
      await pumpWorkout(tester, id);

      final before = await flow.storedWorkout(tester, harness, id);
      await tester.tap(warmup());
      await settle(tester);

      final timer = active.restTimer!;
      expect(timer.phase, RestTimerPhase.running);
      expect(timer.remainingSeconds, 120);
      expect(timer.nextKind, RestKind.warmup);
      final after = await flow.storedWorkout(tester, harness, id);
      expect(
        after!.exercises.single.sets,
        hasLength(before!.exercises.single.sets.length),
      );

      await timer.close();
      await settle(tester);
      // Nach der Pause steht Aufwärmen als vorgewählte Art bereit; ohne
      // neuen Satz bleiben beide Tasten ruhig.
      expect(timer.nextKind, RestKind.warmup);
      expect(find.text('Aufwärmen · 2:00'), findsOneWidget);
      expect(variant(tester, warmup()), GainerPillVariant.tonal);
      expect(variant(tester, normal()), GainerPillVariant.tonal);
      disposeActive();
    });

    testWidgets('vorgewählte Taste startet die angepasste Bereit-Dauer, die '
        'andere bleibt bei ihrer Vorgabe', (tester) async {
      final id = await seedActive(blocks: [twoEmptySets()]);
      await pumpWorkout(tester, id);

      // +15 s aus der großen Ansicht gelten nur für die nächste Pause.
      await tester.runAsync(() => active.restTimer!.adjust(15));
      await settle(tester);
      expect(find.text('Normal · 3:15'), findsOneWidget);
      expect(find.text('Aufwärmen · 2:00'), findsOneWidget);

      await tester.tap(normal());
      await settle(tester);
      expect(active.restTimer!.phase, RestTimerPhase.running);
      expect(active.restTimer!.remainingSeconds, 195);
      await active.restTimer!.close();
      await settle(tester);
      disposeActive();
    });

    testWidgets('VoiceOver nennt Art und Dauer', (tester) async {
      final id = await seedActive(blocks: [twoEmptySets()]);
      await pumpWorkout(tester, id);

      expect(
        find.bySemanticsLabel('Aufwärmpause 2 Minuten starten'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Normale Pause 3 Minuten starten'),
        findsOneWidget,
      );
      disposeActive();
    });

    testWidgets('Schalter „Zwei Pausentasten“ aus zeigt die Einzeltaste und '
        'bleibt gespeichert', (tester) async {
      final id = await seedActive(blocks: [twoEmptySets()]);
      await pumpWorkout(tester, id);

      await tester.tap(_labelled('Weitere Aktionen'));
      await settle(tester);
      final row = find.byKey(const ValueKey('workout-menu-rest-kind-buttons'));
      expect(row, findsOneWidget);
      expect(
        tester
            .widget<GainerSwitch>(
              find.descendant(of: row, matching: find.byType(GainerSwitch)),
            )
            .value,
        isTrue,
      );
      await tester.tap(
        find.descendant(of: row, matching: find.byType(GainerSwitch)),
      );
      await settle(tester);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      expect(single(), findsOneWidget);
      expect(find.textContaining('Pause starten · 3:00'), findsOneWidget);
      expect(normal(), findsNothing);
      expect(warmup(), findsNothing);
      final stored = await harness.repository.preferences.read();
      expect(stored.restKindButtons, isFalse);

      await tester.tap(single());
      await settle(tester);
      expect(active.restTimer!.phase, RestTimerPhase.running);
      expect(active.restTimer!.remainingSeconds, 180);
      disposeActive();
    });

    testWidgets('bleibt nach Minimieren und Wiederöffnen gefüllt', (
      tester,
    ) async {
      final id = await seedActive(blocks: [twoEmptySets()]);
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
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
      await tester.tap(find.text('Öffnen'));
      await settle(tester);
      await recordSet(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      expect(variant(tester, normal()), GainerPillVariant.filled);

      await tester.tap(_labelled('Minimieren'));
      await settle(tester);
      await tester.tap(find.text('Öffnen'));
      await settle(tester);

      expect(variant(tester, normal()), GainerPillVariant.filled);
      disposeActive();
    });

    for (final scale in [1.2, 1.3, 2.0]) {
      testWidgets('bei Textgröße $scale mit Tastatur ohne Überlauf', (
        tester,
      ) async {
        final id = await seedActive(blocks: [twoEmptySets()]);
        usePhoneSize(tester);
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
        _showKeyboard(tester);
        await recordSet(tester);

        expect(tester.takeException(), isNull);
        expect(normal().hitTestable(), findsOneWidget);
        expect(warmup().hitTestable(), findsOneWidget);
        final w = tester.getRect(warmup());
        final n = tester.getRect(normal());
        expect(w.height, greaterThanOrEqualTo(44));
        expect(n.height, greaterThanOrEqualTo(44));
        if (scale >= 1.3) {
          // Untereinander ab der Stapel-Schwelle.
          expect(w.bottom, lessThanOrEqualTo(n.top));
        } else {
          expect(w.top, n.top);
        }
        disposeActive();
      });
    }
  });
}
