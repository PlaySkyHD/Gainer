import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

// Cardio-Blöcke im laufenden Training: Karten „Cardio vorher“ über den Übungen
// und „Cardio danach“ darunter, Haken von Hand und automatisch erledigt durch
// eine Cardio-Einheit derselben Sportart am selben Tag.

const _warmup = WorkoutCardioBlock(
  cardioBlockId: 'cb-warmup',
  placement: CardioBlockPlacement.before,
  kind: CardioBlockKind.warmup,
  activityType: CardioActivityType.elliptical,
  targetMinutes: 5,
  intensity: 'locker, leichtes Anschwitzen',
);

const _cooldown = WorkoutCardioBlock(
  cardioBlockId: 'cb-cooldown',
  placement: CardioBlockPlacement.after,
  kind: CardioBlockKind.cooldown,
  activityType: CardioActivityType.indoorCycling,
  targetMinutes: 10,
);

/// Einheit kurz nach dem Start des Trainings (08:00 UTC), damit sie in jeder
/// Zeitzone am selben lokalen Tag liegt.
CardioSession _session(String id, CardioActivityType type, {DateTime? start}) {
  final startedAt = start ?? DateTime.utc(2026, 10, 17, 8, 5);
  return CardioSession(
    sessionId: id,
    activityType: type,
    startedAtUtc: startedAt,
    endedAtUtc: startedAt.add(const Duration(minutes: 6)),
    heartRateBpm: List.filled(12, 120),
    rrIntervalsMs: const [],
    source: 'healthKit',
    createdAtUtc: startedAt,
    updatedAtUtc: startedAt,
  );
}

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create(cardio: true);
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<String> seed(
    WidgetTester tester, {
    List<WorkoutCardioBlock> blocks = const [_warmup, _cooldown],
    List<CardioSession> sessions = const [],
  }) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [strengthBlock('Bankdrücken', 1)],
    );
    await tester.runAsync(() async {
      final workout = await harness.repository.readWorkout(id);
      await harness.repository.saveWorkout(
        workout!.copyWith(cardioBlocks: blocks),
      );
      for (final session in sessions) {
        await harness.repository.cardio!.saveFinished(session);
      }
    });
    await tester.runAsync(active.load);
    return id;
  }

  Future<void> pumpWorkout(
    WidgetTester tester,
    String id, {
    double textScale = 1,
  }) async {
    usePhoneSize(tester);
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

  Finder workoutList() => find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 150, scrollable: workoutList());
    await tester.pumpAndSettle();
  }

  Finder tick(String id) => find.byKey(ValueKey('cardio-block-tick-$id'));

  IconData tickIcon(WidgetTester tester, String id) =>
      tester.widget<Icon>(tick(id)).icon!;

  testWidgets('„Cardio vorher“ steht über den Übungen, „danach“ darunter', (
    tester,
  ) async {
    final id = await seed(tester);
    await pumpWorkout(tester, id);

    final before = find.byKey(const ValueKey('cardio-blocks-before'));
    expect(before, findsOneWidget);
    expect(find.text('Cardio vorher'), findsOneWidget);
    expect(find.text('Crosstrainer · 5 min'), findsOneWidget);
    expect(
      find.text('Aufwärmen · locker, leichtes Anschwitzen'),
      findsOneWidget,
    );
    final exercise = find.text('Bankdrücken').first;
    expect(
      tester.getTopLeft(before).dy,
      lessThan(tester.getTopLeft(exercise).dy),
    );

    final after = find.byKey(const ValueKey('cardio-blocks-after'));
    await reveal(tester, after);
    expect(find.text('Rad-Ergometer · 10 min'), findsOneWidget);
    expect(
      tester.getTopLeft(after).dy,
      greaterThan(tester.getTopLeft(find.text('Übung hinzufügen').first).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('ohne Blöcke erscheint keine Cardio-Karte', (tester) async {
    final id = await seed(tester, blocks: const []);
    await pumpWorkout(tester, id);

    expect(find.byKey(const ValueKey('cardio-blocks-before')), findsNothing);
    expect(find.byKey(const ValueKey('cardio-blocks-after')), findsNothing);
  });

  testWidgets('Tipp hakt ab und öffnet wieder, gespeichert im Training', (
    tester,
  ) async {
    final id = await seed(tester);
    await pumpWorkout(tester, id);
    expect(tickIcon(tester, _warmup.cardioBlockId), CupertinoIcons.circle);

    await tester.tap(find.text('Crosstrainer · 5 min'));
    await settle(tester);

    expect(
      tickIcon(tester, _warmup.cardioBlockId),
      CupertinoIcons.checkmark_circle_fill,
    );
    var stored = await storedWorkout(tester, harness, id);
    expect(stored!.cardioBlocks.first.completed, isTrue);
    expect(stored.cardioBlocks.last.completed, isFalse);
    expect(stored.exercises.single.sets, hasLength(1));

    await tester.tap(find.text('Crosstrainer · 5 min'));
    await settle(tester);

    stored = await storedWorkout(tester, harness, id);
    expect(stored!.cardioBlocks.first.completed, isFalse);
  });

  testWidgets('Einheit derselben Sportart am selben Tag erledigt den Block', (
    tester,
  ) async {
    final id = await seed(
      tester,
      sessions: [
        _session(
          '11111111-0000-4000-8000-000000000001',
          CardioActivityType.elliptical,
        ),
        // Andere Sportart: erledigt den Rad-Block nicht.
        _session(
          '11111111-0000-4000-8000-000000000002',
          CardioActivityType.rowing,
        ),
      ],
    );
    await pumpWorkout(tester, id);

    expect(
      tickIcon(tester, _warmup.cardioBlockId),
      CupertinoIcons.checkmark_circle_fill,
    );
    expect(
      find.text(
        'Aufwärmen · locker, leichtes Anschwitzen · Cardio-Einheit erfasst',
      ),
      findsOneWidget,
    );

    // Der Haken lässt sich nicht öffnen, solange die Einheit besteht.
    await tester.tap(find.text('Crosstrainer · 5 min'), warnIfMissed: false);
    await settle(tester);
    expect(
      tickIcon(tester, _warmup.cardioBlockId),
      CupertinoIcons.checkmark_circle_fill,
    );
    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.cardioBlocks.first.completed, isFalse);

    await reveal(tester, tick(_cooldown.cardioBlockId));
    expect(tickIcon(tester, _cooldown.cardioBlockId), CupertinoIcons.circle);
  });

  testWidgets('Einheit am Vortag erledigt nichts', (tester) async {
    final id = await seed(
      tester,
      sessions: [
        _session(
          '11111111-0000-4000-8000-000000000003',
          CardioActivityType.elliptical,
          start: DateTime.utc(2026, 10, 16, 8, 5),
        ),
      ],
    );
    await pumpWorkout(tester, id);

    expect(tickIcon(tester, _warmup.cardioBlockId), CupertinoIcons.circle);
    expect(find.textContaining('Cardio-Einheit erfasst'), findsNothing);
  });

  testWidgets('eine während des Trainings importierte Einheit hakt ab', (
    tester,
  ) async {
    final id = await seed(tester);
    await pumpWorkout(tester, id);
    expect(tickIcon(tester, _warmup.cardioBlockId), CupertinoIcons.circle);

    await tester.runAsync(
      () => harness.repository.cardio!.saveFinished(
        _session(
          '11111111-0000-4000-8000-000000000004',
          CardioActivityType.elliptical,
        ),
      ),
    );
    await settle(tester);

    expect(
      tickIcon(tester, _warmup.cardioBlockId),
      CupertinoIcons.checkmark_circle_fill,
    );
  });

  for (final scale in const [1.3, 2.0]) {
    testWidgets('Textgröße $scale läuft nicht über', (tester) async {
      final id = await seed(
        tester,
        sessions: [
          _session(
            '11111111-0000-4000-8000-000000000005',
            CardioActivityType.elliptical,
          ),
        ],
      );
      await pumpWorkout(tester, id, textScale: scale);

      expect(find.text('Crosstrainer · 5 min'), findsOneWidget);
      await reveal(tester, find.text('Rad-Ergometer · 10 min'));
      expect(tester.takeException(), isNull);
    });
  }
}
