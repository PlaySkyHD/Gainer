import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/timer/training_rest_settings_repository.dart';
import 'package:gainer_mobile/domain/models/training/day_hint.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/calendar/day_hint_card.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_analysis_screen.dart';

import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

final _card = find.byKey(const ValueKey('day-hint-card'));
final _action = find.byKey(const ValueKey('day-hint-action'));
final _dismiss = find.byKey(const ValueKey('day-hint-dismiss'));

/// Heute „Pull“ mit Kreuzheben, das einen Deload braucht; gestern „Push“
/// verpasst. Mit [pullToday] `false` ist heute Ruhetag.
Future<CalendarHarness> _seed(
  WidgetTester tester, {
  bool pullToday = true,
}) async {
  final harness = await createCalendarHarness(tester);
  await tester.runAsync(() async {
    final training = harness.training;
    final deadlift = await seedExercise(training, name: 'Kreuzheben');
    final pull = await seedPlan(
      training,
      name: 'Pull',
      entries: [planEntry(training, exerciseId: deadlift.id)],
    );
    final push = await harness.plan('Push');
    for (final (day, repetitions) in [(9, 10), (12, 8), (15, 6)]) {
      final start = DateTime.utc(2026, 10, day, 10);
      await training.seedWorkout(
        title: 'Pull',
        start: start,
        end: start.add(const Duration(hours: 1)),
        blocks: [
          WorkoutBlock(
            workoutExerciseId: testId(700 + day),
            sourceExerciseId: deadlift.id,
            exerciseNameSnapshot: deadlift.name,
            exerciseTypeSnapshot: ExerciseKind.strength,
            sets: [
              for (var i = 0; i < 3; i++)
                LoggedSet(
                  setId: testId(800 + day * 10 + i),
                  weightKg: 135,
                  repetitions: repetitions,
                ),
            ],
          ),
        ],
      );
    }
    await harness.weekly([
      null,
      null,
      push.planId,
      if (pullToday) pull.planId else null,
      null,
      null,
      null,
    ], validFrom: LocalDay(2026, 10, 20));
  });
  return harness;
}

int _signalKeys() => find
    .byType(GainerSignalSurface)
    .evaluate()
    .where(
      (e) => (e.widget as GainerSignalSurface).kind == GainerSignalKind.key,
    )
    .length;

void main() {
  testWidgets('nur der Deload, öffnet die Übung, keine zweite Signaltaste', (
    tester,
  ) async {
    final harness = await _seed(tester);
    await pumpCalendar(tester, harness, overview: fakeOverview());

    expect(_card, findsOneWidget);
    expect(find.text('Kreuzheben: leichter trainieren'), findsOneWidget);
    expect(_signalKeys(), 1);
    // Direkt unter dem Trainingspanel, vor der Ernährung.
    expect(
      tester.getTopLeft(_card).dy,
      greaterThan(tester.getBottomLeft(find.byType(GainerNowPanel)).dy),
    );

    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TrainingAnalysisExerciseScreen>(
            find.byType(TrainingAnalysisExerciseScreen),
          )
          .exercise
          .name,
      'Kreuzheben',
    );
  });

  testWidgets('× blendet aus, auch nach einem Neustart', (tester) async {
    final harness = await _seed(tester);
    await pumpCalendar(tester, harness);

    await tester.tap(_dismiss);
    await settle(tester);
    expect(_card, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pumpCalendar(tester, harness);
    expect(shownDay(calendarToday), findsOneWidget);
    expect(_card, findsNothing);
  });

  testWidgets('Heute nachholen lässt den Hinweis verschwinden', (tester) async {
    final harness = await _seed(tester, pullToday: false);
    await pumpCalendar(tester, harness);
    expect(find.text('Push vom Mittwoch verpasst'), findsOneWidget);

    await tester.tap(_action);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Heute nachholen'));
    await settle(tester);

    expect(_card, findsNothing);
    expect(find.byType(GainerNowPanel), findsOneWidget);
  });

  testWidgets('ohne Vorschläge als Vorwerte nur das verpasste Training', (
    tester,
  ) async {
    final harness = await _seed(tester);
    var ids = 7000;
    final settings = TrainingRestSettingsRepository(
      store: harness.training.store,
      ids: () => testId(ids++),
      clock: () => harness.training.now,
    );
    await tester.runAsync(
      () => settings.save(suggestionsAsPreviousValues: false),
    );
    final active = ActiveWorkoutController(
      harness.repository,
      restSettings: settings,
    );
    addTearDown(active.dispose);
    await pumpCalendar(tester, harness, activeWorkout: active);

    expect(find.text('Push vom Mittwoch verpasst'), findsOneWidget);
  });

  testWidgets('andere Tage und laufendes Training ohne Karte', (tester) async {
    final harness = await _seed(tester);
    final active = ActiveWorkoutController(harness.repository);
    addTearDown(active.dispose);
    await pumpCalendar(tester, harness, activeWorkout: active);
    expect(_card, findsOneWidget);

    await tapDay(tester, calendarToday.addDays(-1));
    expect(_card, findsNothing);
    await tapDay(tester, calendarToday);
    expect(_card, findsOneWidget);

    await tester.runAsync(() async {
      await harness.repository.startEmpty();
      await active.load();
    });
    await settle(tester);
    expect(_card, findsNothing);
  });

  testWidgets('neuer Tag bei offener App prüft neu', (tester) async {
    final harness = await _seed(tester);
    await pumpCalendar(tester, harness);
    await tester.tap(_dismiss);
    await settle(tester);
    expect(_card, findsNothing);

    harness.training.now = calendarNow.add(const Duration(days: 1));
    // Die Uhr der App steht auf dem neuen Tag; ein Tipp auf „Heute“ lädt nur
    // den Kalender.
    await tapDay(tester, calendarToday.addDays(-3));
    await tester.scrollUntilVisible(
      find.text('Heute').hitTestable().last,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Heute').last);
    await settle(tester);

    expect(shownDay(calendarToday.addDays(1)), findsOneWidget);
    expect(_card, findsOneWidget);
  });

  group('Karte', () {
    const longNames = ['Kniebeugen', 'Beinpresse', 'Beinbeuger'];

    Future<void> pumpCard(
      WidgetTester tester,
      DayHint hint, {
      double textScale = 1,
    }) => tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: ListView(
          children: [
            DayHintCard(
              hint: hint,
              today: calendarToday,
              weightUnit: WeightUnit.kg,
              onOpen: () {},
              onDismiss: () {},
            ),
          ],
        ),
      ),
    );

    testWidgets('VoiceOver: Inhalt, Aktion, ausblenden', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpCard(
        tester,
        const ShortNightHint(sleepMinutes: 340, exerciseNames: longNames),
      );

      expect(
        tester.semantics
            .simulatedAccessibilityTraversal()
            .map((node) => node.label)
            .where((label) => label.isNotEmpty),
        [
          'Heute wichtig. Kurze Nacht: Gewicht halten. Letzte Nacht '
              '5 h 40 min Schlaf. Betrifft: Kniebeugen, Beinpresse und '
              '1 weitere',
          'Analyse ansehen',
          'Hinweis für heute ausblenden',
        ],
      );
      expect(tester.getSize(_dismiss), const Size.square(44));
      handle.dispose();
    });

    testWidgets('320 pt mit Textgröße 2 läuft nicht über', (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpCard(
        tester,
        const ShortNightHint(sleepMinutes: 340, exerciseNames: longNames),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(tester.getTopRight(_dismiss), tester.getTopRight(_card));
    });

    test('vor genau einer Woche steht das Datum statt des Wochentags', () {
      String title(int daysAgo) => dayHintTexts(
        MissedTrainingHint(
          ScheduledTraining(
            planId: 'p',
            planName: 'Push',
            date: calendarToday.addDays(-daysAgo),
            originDate: calendarToday.addDays(-daysAgo),
            status: ScheduledTrainingStatus.missed,
          ),
        ),
        today: calendarToday,
        unit: WeightUnit.kg,
      ).title;

      expect(title(6), 'Push vom Freitag verpasst');
      expect(title(7), 'Push vom Do., 15. Okt. verpasst');
    });
  });

  testWidgets('Karte mit Deload', (tester) async {
    tester.view.physicalSize = const Size(390, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = await _seed(tester);
    await pumpCalendar(tester, harness);

    expect(_card, findsOneWidget);
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/calendar_day_hint_light.png'),
    );
  }, tags: ['golden']);
}
