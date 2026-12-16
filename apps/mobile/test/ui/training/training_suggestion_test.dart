import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

// Vorschlag als Vorwert (#897): Bankdrücken mit 90 kg × 12 in allen Sätzen
// ergibt „Gewicht erhöhen“ auf 92,5 kg × 6 (Standardbereich 6–12 Wdh.).

WorkoutBlock _bench(String id, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

List<LoggedSet> _sets(String prefix, double kg, int reps, {int count = 3}) => [
  for (var i = 0; i < count; i++)
    LoggedSet(setId: '$prefix-$i', weightKg: kg, repetitions: reps),
];

/// Vier abgeschlossene Trainings; das letzte endet mit [last].
Future<void> _seedHistory(
  WidgetTester tester,
  TrainingHarness harness, {
  List<LoggedSet>? last,
}) => tester.runAsync(() async {
  final sessions = [
    (DateTime.utc(2026, 9, 15, 8), _sets('a', 85, 10)),
    (DateTime.utc(2026, 9, 29, 8), _sets('b', 87.5, 10)),
    (DateTime.utc(2026, 10, 6, 8), _sets('c', 87.5, 12)),
    (DateTime.utc(2026, 10, 13, 8), last ?? _sets('d', 90, 12)),
  ];
  for (final (index, (start, sets)) in sessions.indexed) {
    await harness.seedWorkout(
      title: 'Push $index',
      start: start,
      end: start.add(const Duration(hours: 1)),
      blocks: [_bench('old-$index', sets)],
    );
  }
});

/// Check-in mit Schlaf am Trainingstag (17. Oktober).
Future<void> _seedSleep(
  WidgetTester tester,
  TrainingHarness harness,
  int minutes,
) => tester.runAsync(() async {
  var id = 700;
  await BodyRepository(
    store: harness.store,
    clock: () => harness.now,
    ids: () => '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
  ).saveCheckIn(
    DailyCheckInInput(
      localDate: '2026-10-17',
      weightKg: 80,
      sleepMinutes: minutes,
    ),
  );
});

/// Aktives Körperziel Cut seit dem 1. September.
Future<void> _seedCut(WidgetTester tester, TrainingHarness harness) =>
    tester.runAsync(() async {
      var id = 800;
      await BodyRepository(
        store: harness.store,
        clock: () => harness.now,
        ids: () =>
            '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
      ).activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 85,
        targetWeightKg: 80,
        startDate: '2026-09-01',
        targetDate: null,
      );
    });

CupertinoTextField _field(WidgetTester tester, int index) => tester
    .widget<CupertinoTextField>(find.byType(CupertinoTextField).at(index));

/// Platzhalter von Gewicht und Wiederholungen des Satzes [set] (ohne RIR).
(String?, String?) _placeholders(WidgetTester tester, int set) => (
  _field(tester, set * 2).placeholder,
  _field(tester, set * 2 + 1).placeholder,
);

Finder get _hint => find.byKey(const ValueKey('suggestion-hint'));

String? _hintLabel(WidgetTester tester) =>
    tester.widget<Semantics>(_hint).properties.label;

GainerSwitch _switchOf(WidgetTester tester, String key) =>
    tester.widget<GainerSwitch>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(GainerSwitch),
      ),
    );

/// Sammelt VoiceOver-Ansagen.
List<String> _captureAnnouncements(WidgetTester tester) {
  final messages = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockDecodedMessageHandler(SystemChannels.accessibility, (
    message,
  ) async {
    final data = (message as Map)['data'] as Map?;
    if (data?['message'] case final String text) messages.add(text);
    return null;
  });
  addTearDown(
    () => messenger.setMockDecodedMessageHandler(
      SystemChannels.accessibility,
      null,
    ),
  );
  return messages;
}

void main() {
  late TrainingHarness harness;
  late FakeTrainingRestSettings settings;
  late ActiveWorkoutController active;

  setUp(() {
    settings = FakeTrainingRestSettings();
  });

  Future<void> create(WidgetTester tester) async {
    final created = await tester.runAsync(TrainingHarness.create);
    harness = created!;
    addTearDown(() => tester.runAsync(harness.dispose));
    active = ActiveWorkoutController(
      harness.repository,
      restSettings: settings,
    );
    addTearDown(active.dispose);
  }

  Future<String> open(
    WidgetTester tester,
    List<LoggedSet> sets, {
    List<LoggedSet>? last,
    int? sleepMinutes,
    bool cut = false,
  }) async {
    await create(tester);
    await _seedHistory(tester, harness, last: last);
    if (sleepMinutes != null) await _seedSleep(tester, harness, sleepMinutes);
    if (cut) await _seedCut(tester, harness);
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_bench('now', sets)],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    return id;
  }

  const empty = [
    LoggedSet(setId: 's1'),
    LoggedSet(setId: 's2'),
    LoggedSet(setId: 's3'),
    LoggedSet(setId: 's4'),
  ];

  testWidgets('Vorschlag füllt Arbeitssätze mit Höchstgewicht und Sätze ohne '
      'Vorwert, die Fußzeile bleibt beim letzten Mal', (tester) async {
    await open(tester, empty);

    for (var set = 0; set < 4; set++) {
      expect(_placeholders(tester, set), ('92,5', '6'), reason: 'Satz $set');
    }
    expect(find.text('zuletzt 90 × 12'), findsOneWidget);
    expect(_hint, findsOneWidget);
    expect(
      find.textContaining(
        'Vorschlag: 92,5 kg × 6 · Oberes Ende von 6–12 Wdh. in allen '
        'Sätzen erreicht.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      _hintLabel(tester),
      allOf(contains('92,5 Kilogramm mal 6'), contains('Oberes Ende')),
    );
    // Die Hinweiszeile ist nicht tippbar.
    expect(
      find.descendant(of: _hint, matching: find.byType(GainerPressable)),
      findsNothing,
    );
  });

  testWidgets('Satzlabel übernimmt den Vorschlag oder ergänzt nur das leere '
      'Feld; Sätze mit den Werten vom letzten Mal oder dem Vorschlag öffnen '
      'sich wieder', (tester) async {
    final id = await open(tester, const [
      // Werte vom letzten Mal, etwa von der Uhr.
      LoggedSet(setId: 's1', weightKg: 90, repetitions: 12),
      LoggedSet(setId: 's2'),
      LoggedSet(setId: 's3', weightKg: 100),
    ]);
    final messages = _captureAnnouncements(tester);
    Future<(double?, int?)> storedSet(int index) async {
      final set = (await storedWorkout(
        tester,
        harness,
        id,
      ))!.exercises.single.sets[index];
      return (set.weightKg, set.repetitions);
    }

    await tester.tap(labelled('Satz 1, erfasst, wieder öffnen'));
    await settle(tester);
    expect(await storedSet(0), (null, null));

    messages.clear();
    await tester.tap(labelled('Satz 2, Vorwert übernehmen'));
    await settle(tester);
    expect(await storedSet(1), (92.5, 6));
    // Ein vollständig übernommener Satz gilt wie beim Vorwert als erfasst;
    // die Ansagen bleiben unverändert und nennen keinen Vorschlag.
    expect(messages, ['Bankdrücken: Satz 2 erfasst']);

    messages.clear();
    await tester.tap(labelled('Satz 3, Vorwert übernehmen'));
    await settle(tester);
    expect(await storedSet(2), (100, 6));
    expect(messages, ['Bankdrücken: Satz 3 erfasst']);

    harness.now = harness.now.add(const Duration(seconds: 2));
    await tester.tap(labelled('Satz 2, erfasst, wieder öffnen'));
    await settle(tester);
    expect(await storedSet(1), (null, null));
    expect(_placeholders(tester, 1), ('92,5', '6'));
    await finishConfirmation(tester);
  });

  testWidgets('„Satz erledigt“ der Uhr ohne Werte und „Mit Vorwerten '
      'beenden“ nehmen die Werte vom letzten Mal', (tester) async {
    final id = await open(tester, empty.sublist(0, 2));
    expect(_placeholders(tester, 0), ('92,5', '6'));

    await tester.runAsync(
      () => active.screenFor(id)!.applyPreviousValues('now', 's1'),
    );
    await settle(tester);
    final first = (await storedWorkout(
      tester,
      harness,
      id,
    ))!.exercises.single.sets.first;
    expect((first.weightKg, first.repetitions), (90, 12));

    await tester.tap(find.text('Beenden'));
    await settle(tester);
    await tester.tap(find.text('Mit Vorwerten beenden'));
    await settle(tester);

    final sets = (await storedWorkout(
      tester,
      harness,
      id,
    ))!.exercises.single.sets;
    expect(
      [for (final s in sets) (s.weightKg, s.repetitions)],
      [(90, 12), (90, 12)],
    );
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  });

  testWidgets('kurze Nacht hält das Gewicht mit Schlaf in der Begründung', (
    tester,
  ) async {
    await open(tester, empty.sublist(0, 2), sleepMinutes: 340);

    expect(_placeholders(tester, 0), ('90', '12'));
    expect(
      find.textContaining(
        'Vorschlag: 90 kg × 12 · Gewicht halten: letzte Nacht 5 h 40 min '
        'Schlaf (6 h oder weniger).',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('im Cut hält der Vorschlag Gewicht und Wiederholungen (#959)', (
    tester,
  ) async {
    await open(
      tester,
      empty.sublist(0, 2),
      last: _sets('d', 90, 10),
      cut: true,
    );

    expect(_placeholders(tester, 0), ('90', '10'));
    expect(
      find.textContaining(
        'Vorschlag: 90 kg × 10 · Im Cut: halten. Mehr Wdh. sind ein Plus.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      _hintLabel(tester),
      'Vorschlag: 90 Kilogramm mal 10. Im Cut: halten. Mehr Wdh. sind ein '
      'Plus.',
    );
  });

  testWidgets('Trainingsmenü schaltet Vorschläge und Hinweis und speichert', (
    tester,
  ) async {
    await open(tester, empty.sublist(0, 2));

    await tester.tap(labelled('Weitere Aktionen'));
    await settle(tester);
    const suggestions = 'workout-menu-suggestions';
    const hint = 'workout-menu-suggestion-hint';
    expect(_switchOf(tester, suggestions).value, isTrue);
    expect(_switchOf(tester, hint).value, isTrue);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey(hint)),
        matching: find.byType(GainerSwitch),
      ),
    );
    await settle(tester);
    expect(settings.switchSaves, [(suggestions: null, hint: false)]);
    // Hinweis aus behält den Vorschlag als Platzhalter.
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    expect(_placeholders(tester, 0), ('92,5', '6'));
    expect(_hint, findsNothing);

    await tester.tap(labelled('Weitere Aktionen'));
    await settle(tester);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey(suggestions)),
        matching: find.byType(GainerSwitch),
      ),
    );
    await settle(tester);
    expect(settings.switchSaves.last, (suggestions: false, hint: null));
    expect(find.byKey(const ValueKey(hint)), findsNothing);

    // Schalter aus zeigt die Werte vom letzten Mal ohne Hinweis.
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    expect(_placeholders(tester, 0), ('90', '12'));
    expect(_hint, findsNothing);
  });

  testWidgets('„Als Nächstes“ in der Pausenleiste zeigt den Vorschlag', (
    tester,
  ) async {
    final fixture = RestTimerFixture();
    addTearDown(fixture.disposeControllers);
    final created = await tester.runAsync(TrainingHarness.create);
    harness = created!;
    addTearDown(() => tester.runAsync(harness.dispose));
    active = activeWorkoutWithTimers(harness, fixture);
    addTearDown(active.dispose);
    await _seedHistory(tester, harness);
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_bench('now', empty.sublist(0, 2))],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tester.runAsync(() => active.restTimer!.startShortcut(60));
    await settle(tester);

    expect(find.text('Bankdrücken · Satz 1'), findsOneWidget);
    expect(find.text('92,5 kg × 6'), findsOneWidget);
    expect(find.text('90 kg × 12'), findsNothing);
  });
}
