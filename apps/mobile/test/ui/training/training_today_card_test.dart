import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/schedule_day_actions.dart';
import 'package:gainer_mobile/ui/features/training/training_today_card.dart';
import 'package:gainer_mobile/ui/features/training/workout_elapsed_text.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../core/signal_budget.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Die Harness-Uhr steht auf Samstag, 17.10.2026, 9:00 UTC.

typedef _Report = (String plan, ScheduledTrainingChoice? choice);

void main() {
  late TrainingHarness harness;

  setUp(() async => harness = await TrainingHarness.create());
  tearDown(() => harness.dispose());

  Future<void> saveCycle(List<String?> planIds) =>
      harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [for (final id in planIds) TrainingScheduleSlot(planId: id)],
        todaySlotIndex: 0,
      );

  Future<List<_Report>> pumpCard(
    WidgetTester tester, {
    TrainingTodayLayout layout = TrainingTodayLayout.inline,
    List<String> exercises = const [],
    ValueChanged<String>? onStart,
  }) async {
    final projection = await tester.runAsync(
      harness.repository.schedule.readProjection,
    );
    final reports = <_Report>[];
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TrainingTodayCard(
                projection: projection!,
                onStart: onStart ?? (_) {},
                onSetup: () {},
                onActions: (training, {choice}) =>
                    reports.add((training.planName, choice)),
                layout: layout,
                exerciseNamesOf: (_) => exercises,
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    return reports;
  }

  group('Panel der Übersicht (Spec 9.1)', () {
    testWidgets('offenes Training: Kennung, Planname, Übungen und Signal', (
      tester,
    ) async {
      late String pushId;
      await tester.runAsync(() async {
        final push = await seedPlan(harness, name: 'Ganzkörper A');
        pushId = push.planId;
        await saveCycle([push.planId, null]);
      });
      final started = <String>[];
      await pumpCard(
        tester,
        layout: TrainingTodayLayout.panel,
        exercises: const ['Kniebeuge', 'Bankdrücken', 'Rudern'],
        onStart: started.add,
      );

      expect(findKennung('Heute · Training'), findsOneWidget);
      expect(find.text('Ganzkörper A'), findsOneWidget);
      expect(find.text('Kniebeuge · Bankdrücken · Rudern'), findsOneWidget);
      // Jetzt-Panel (R5 D.5): Kicker, großer Titel als Überschrift, genau
      // eine Glow-Fläche.
      final panel = find.byType(GainerNowPanel);
      expect(panel, findsOneWidget);
      expect(tester.widget<GainerNowPanel>(panel).kicker, 'Heute · Training');
      expect(
        tester.widget<GainerKennung>(find.byType(GainerKennung)).kicker,
        isTrue,
      );
      expect(countGlows(tester), 1);
      final start = tester.widget<GainerPillButton>(
        find.byKey(const ValueKey('training-today-start')),
      );
      expect(start.label, 'Training starten');
      expect(start.variant, GainerPillVariant.filled);
      expect(countSignalSurfaces(tester).keys, 1);
      // „…“ als kleine Werkzeugtaste rechts im Kopf, auf Höhe der Kennung.
      final menu = find.byKey(const ValueKey('training-today-actions'));
      expect(
        tester.widget<GainerMenuButton>(find.byType(GainerMenuButton)).plain,
        isTrue,
      );
      expect(
        (tester.getCenter(menu).dy -
                tester.getCenter(findKennung('Heute · Training')).dy)
            .abs(),
        lessThan(2),
      );

      await tester.tap(find.byKey(const ValueKey('training-today-start')));
      await settle(tester);
      expect(started, [pushId]);
    });

    testWidgets('mehr als drei Übungen: die ersten drei und „N weitere“', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final push = await seedPlan(harness, name: 'Push');
        await saveCycle([push.planId, null]);
      });
      await pumpCard(
        tester,
        layout: TrainingTodayLayout.panel,
        exercises: const ['A', 'B', 'C', 'D', 'E'],
      );

      expect(find.text('A · B · C · 2 weitere'), findsOneWidget);
    });

    testWidgets('Ruhetag: kompakte Zeile ohne Taste', (tester) async {
      await tester.runAsync(() async {
        final pull = await seedPlan(harness, name: 'Pull');
        await saveCycle([null, pull.planId]);
      });
      await pumpCard(tester, layout: TrainingTodayLayout.panel);

      expect(findKennung('Heute · Training'), findsOneWidget);
      expect(find.text('Ruhetag'), findsOneWidget);
      expect(find.textContaining('Nächstes: Pull am'), findsOneWidget);
      expect(find.byType(GainerPillButton), findsNothing);
      expect(countSignalSurfaces(tester).groups, 0);
      // Ruhetag: kein Jetzt-Panel, kein Glow.
      expect(find.byType(GainerNowPanel), findsNothing);
      expect(countGlows(tester), 0);
    });

    testWidgets('erledigt: Haken-Quadrat in Textfarbe statt Signal', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final push = await seedPlan(harness, name: 'Push');
        await saveCycle([push.planId, null]);
        await seedFinishedFromPlan(
          harness,
          push,
          DateTime.utc(2026, 10, 17, 7),
        );
      });
      harness.now = DateTime.utc(2026, 10, 17, 9);
      await pumpCard(tester, layout: TrainingTodayLayout.panel);

      expect(find.text('Push · erledigt'), findsOneWidget);
      expect(find.byType(TrainingDoneMark), findsOneWidget);
      expect(find.byType(GainerPillButton), findsNothing);
      expect(countSignalSurfaces(tester).groups, 0);
      expect(countGlows(tester), 0);
    });
  });

  test('showsMainAction: offen oder laufend ja, sonst nein', () async {
    final push = await seedPlan(harness, name: 'Push');
    final noSchedule = await harness.repository.schedule.readProjection();
    expect(
      TrainingTodayCard.showsMainAction(noSchedule, running: false),
      isFalse,
    );
    expect(
      TrainingTodayCard.showsMainAction(noSchedule, running: true),
      isTrue,
    );
    await saveCycle([push.planId, null]);
    final open = await harness.repository.schedule.readProjection();
    expect(TrainingTodayCard.showsMainAction(open, running: false), isTrue);
    await saveCycle([null, push.planId]);
    final rest = await harness.repository.schedule.readProjection();
    expect(TrainingTodayCard.showsMainAction(rest, running: false), isFalse);
  });

  testWidgets('der Trainings-Tab zeigt ein Jetzt-Panel mit Kicker „Heute“, '
      'Übungen und „Starten“ (R5 E #8)', (tester) async {
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Ganzkörper A');
      await saveCycle([push.planId, null]);
    });
    await pumpCard(
      tester,
      exercises: const ['Kniebeuge', 'Bankdrücken', 'Rudern', 'Dips', 'Plank'],
    );

    final panel = tester.widget<GainerNowPanel>(find.byType(GainerNowPanel));
    expect(panel.kicker, 'Heute');
    expect(panel.title, 'Ganzkörper A');
    expect(findKennung('Heute'), findsOneWidget);
    expect(
      find.text('Kniebeuge · Bankdrücken · Rudern · 2 weitere'),
      findsOneWidget,
    );
    final start = tester.widget<GainerPillButton>(
      find.byKey(const ValueKey('training-today-start')),
    );
    expect(start.label, 'Starten');
    expect(start.variant, GainerPillVariant.filled);
    expect(find.text('Heute: Ganzkörper A'), findsNothing);
    expect(findKennung('Heute · Training'), findsNothing);
    expect(countSignalSurfaces(tester).keys, 1);
    expect(countGlows(tester), 1);
    // Der Titel ist eine Überschrift.
    expect(
      tester.getSemantics(find.text('Ganzkörper A')).flagsCollection.isHeader,
      isTrue,
    );
  });

  testWidgets('Ruhetag im Trainings-Tab: Karte ohne Jetzt-Panel und Glow', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final pull = await seedPlan(harness, name: 'Pull');
      await saveCycle([null, pull.planId]);
    });
    await pumpCard(tester);

    expect(find.byType(GainerNowPanel), findsNothing);
    expect(countGlows(tester), 0);
    expect(find.textContaining('Ruhetag'), findsOneWidget);
  });

  testWidgets('Mitternacht dunkel: Kicker in Akzenttext, ein Glow', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Push');
      await saveCycle([push.planId, null]);
    });
    final projection = await tester.runAsync(
      harness.repository.schedule.readProjection,
    );
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: Brightness.dark,
        home: GainerDesign(
          colorWorld: GainerColorWorlds.mitternacht,
          child: CupertinoPageScaffold(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TrainingTodayCard(
                  projection: projection!,
                  onStart: (_) {},
                  onSetup: () {},
                  onActions: (_, {choice}) {},
                  layout: TrainingTodayLayout.panel,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);

    final context = tester.element(find.byType(GainerNowPanel));
    final colors = GainerDesign.colorsOf(context);
    expect(colors.style.glow, isTrue);
    expect(countGlows(tester), 1);
    final kicker = tester.widget<Text>(
      find.descendant(
        of: find.byType(GainerKennung),
        matching: find.byType(Text),
      ),
    );
    expect(kicker.style?.color, colors.kicker);
    expect(colors.kicker, isNot(colors.secondaryText));
    expect(countSignalSurfaces(tester).keys, 1);
  });

  // Council R4 S5 (seit R3 offen): Läuft ein Training, zeigt es die
  // minimierte Leiste über der Tableiste mit Zeit. Die Karte nennt es nur
  // noch als kurze ruhige Zeile, ohne zweite Zeitanzeige, ohne Signaltaste
  // und ohne Jetzt-Panel; ein Tipp öffnet es wie die Leiste.
  group('laufendes Training', () {
    late ActiveWorkoutController active;

    setUp(() => active = ActiveWorkoutController(harness.repository));
    tearDown(() => active.dispose());

    Future<int> pumpRunning(
      WidgetTester tester, {
      required TrainingTodayLayout layout,
      GainerColorWorld world = GainerColorWorlds.standard,
      Brightness brightness = Brightness.light,
      double textScale = 1,
      Size? size,
    }) async {
      await tester.runAsync(() async {
        final push = await seedPlan(harness, name: 'Ganzkörper A');
        await saveCycle([push.planId, null]);
        await harness.seedWorkout(
          title: 'Ganzkörper A',
          start: DateTime.utc(2026, 10, 17, 8),
          blocks: const [],
        );
        await active.load();
      });
      final projection = await tester.runAsync(
        harness.repository.schedule.readProjection,
      );
      var resumed = 0;
      usePhoneSize(tester);
      if (size != null) tester.view.physicalSize = size;
      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          world: world,
          textScale: textScale,
          home: CupertinoPageScaffold(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TrainingTodayCard(
                  projection: projection!,
                  onStart: (_) {},
                  onSetup: () {},
                  onActions: (_, {choice}) {},
                  activeWorkout: active,
                  onResume: () => resumed++,
                  layout: layout,
                  exerciseNamesOf: (_) => const ['Kniebeuge', 'Bankdrücken'],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return resumed;
    }

    for (final layout in TrainingTodayLayout.values) {
      testWidgets('${layout.name}: kurze Zeile ohne Zeit, Taste und Glow', (
        tester,
      ) async {
        await pumpRunning(tester, layout: layout);

        expect(find.byType(WorkoutElapsedText), findsNothing);
        expect(find.textContaining('Trainingszeit'), findsNothing);
        expect(find.textContaining(RegExp(r'\d:\d\d')), findsNothing);
        expect(find.text('Fortsetzen'), findsNothing);
        expect(find.byType(GainerPillButton), findsNothing);
        expect(find.byType(GainerNowPanel), findsNothing);
        expect(countSignalSurfaces(tester).groups, 0);
        expect(countGlows(tester), 0);
        expect(
          find.byKey(const ValueKey('training-today-card')),
          findsOneWidget,
        );
        final line = layout == TrainingTodayLayout.panel
            ? 'Ganzkörper A · läuft'
            : 'Läuft: Ganzkörper A';
        expect(find.text(line), findsOneWidget);
        // Dasselbe Zeichen wie die Leiste verbindet beide.
        expect(find.byIcon(CupertinoIcons.timer), findsOneWidget);
      });
    }

    testWidgets('ein Tipp öffnet das laufende Training', (tester) async {
      var resumed = 0;
      await tester.runAsync(() async {
        final push = await seedPlan(harness, name: 'Ganzkörper A');
        await saveCycle([push.planId, null]);
        await harness.seedWorkout(
          title: 'Ganzkörper A',
          start: DateTime.utc(2026, 10, 17, 8),
          blocks: const [],
        );
        await active.load();
      });
      final projection = await tester.runAsync(
        harness.repository.schedule.readProjection,
      );
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: CupertinoPageScaffold(
            child: SafeArea(
              child: TrainingTodayCard(
                projection: projection!,
                onStart: (_) {},
                onSetup: () {},
                onActions: (_, {choice}) {},
                activeWorkout: active,
                onResume: () => resumed++,
                layout: TrainingTodayLayout.panel,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Ganzkörper A · läuft'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(resumed, 1);
    });

    testWidgets('VoiceOver: ein Button „Ganzkörper A läuft“ ohne Zeit', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpRunning(tester, layout: TrainingTodayLayout.panel);

      final node = tester.getSemantics(
        find.byKey(const ValueKey('training-today-running')),
      );
      expect(node.label, 'Ganzkörper A läuft');
      expect(node.flagsCollection.isButton, isTrue);
      semantics.dispose();
    });

    testWidgets('Mitternacht dunkel: kein Glow, kein Signal', (tester) async {
      await pumpRunning(
        tester,
        layout: TrainingTodayLayout.panel,
        world: GainerColorWorlds.mitternacht,
        brightness: Brightness.dark,
      );

      expect(countGlows(tester), 0);
      expect(countSignalSurfaces(tester).groups, 0);
    });

    testWidgets('das laufende Training bleibt die Hauptsache: „Check-in '
        'eintragen“ wird nicht zur Signaltaste', (tester) async {
      final projection = await tester.runAsync(
        harness.repository.schedule.readProjection,
      );
      expect(
        TrainingTodayCard.showsMainAction(projection!, running: true),
        isTrue,
      );
    });

    // Mit echten Schriften auf 320 pt: bei Textgröße 2,0 und knapp unter
    // der Stapelschwelle (1,49) läuft nichts über, und der Planname bricht
    // nicht mitten im Wort um. Am Dateiende, weil die Schriften danach für
    // die ganze Datei gelten.
    group('echte Schriften auf 320 pt', () {
      setUpAll(loadGainerFonts);

      for (final layout in TrainingTodayLayout.values) {
        for (final scale in [1.49, 2.0]) {
          testWidgets('${layout.name}, Textgröße $scale: kein Überlauf, '
              '„Ganzkörper“ in einer Zeile', (tester) async {
            await pumpRunning(
              tester,
              layout: layout,
              textScale: scale,
              size: const Size(320, 700),
            );

            expect(tester.takeException(), isNull);
            final paragraph = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .firstWhere(
                  (box) => box.text.toPlainText().contains('Ganzkörper'),
                );
            final text = paragraph.text.toPlainText();
            final start = text.indexOf('Ganzkörper');
            final boxes = paragraph.getBoxesForSelection(
              TextSelection(
                baseOffset: start,
                extentOffset: start + 'Ganzkörper'.length,
              ),
            );
            expect(
              boxes.map((box) => box.top).toSet(),
              hasLength(1),
              reason: text,
            );
          });
        }
      }
    });
  });

  testWidgets('das Pull-down meldet Training und gewählte Aktion', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Push');
      final pull = await seedPlan(harness, name: 'Pull');
      await saveCycle([push.planId, pull.planId, null]);
    });
    final reports = await pumpCard(tester);

    await tester.tap(find.byKey(const ValueKey('training-today-actions')));
    await settle(tester);
    await tester.tap(find.text('Überspringen'));
    await settle(tester);
    expect(reports, [('Push', ScheduledTrainingChoice.skip)]);

    // Langes Drücken wählt noch nichts: Der Aufrufer zeigt das Sheet.
    await tester.longPress(find.byKey(const ValueKey('training-today-card')));
    await settle(tester);
    expect(reports.last, ('Push', null));
  });

  testWidgets('der Knopf „…“ steht ruhig ohne Fläche im Kartenkopf', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Push');
      await saveCycle([push.planId, null]);
    });
    await pumpCard(tester);
    final menu = tester.widget<GainerMenuButton>(find.byType(GainerMenuButton));
    expect(menu.plain, isTrue);
  });

  testWidgets('zwei Trainings heute: je Training ein Abschnitt mit Namen', (
    tester,
  ) async {
    // Gestern Push verpasst und heute nachgeholt, heute ohnehin Pull.
    harness.now = DateTime.utc(2026, 10, 16, 9);
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Push');
      final pull = await seedPlan(harness, name: 'Pull');
      await saveCycle([push.planId, pull.planId]);
    });
    harness.now = DateTime.utc(2026, 10, 17, 9);
    await tester.runAsync(() async {
      final projection = await harness.repository.schedule.readProjection();
      final missed = projection
          .day(projection.today.addDays(-1))
          .trainings
          .single;
      await harness.repository.schedule.applyAction(
        missed,
        const ScheduleAction.catchUpToday(),
      );
    });
    final reports = await pumpCard(tester);

    await tester.tap(find.byKey(const ValueKey('training-today-actions')));
    await settle(tester);
    // Überschriften statt „Pull: Überspringen“ in jedem Eintrag.
    expect(
      find.descendant(
        of: find.byType(CupertinoMenuAnchor),
        matching: find.textContaining(': '),
      ),
      findsNothing,
    );
    final pullTitle = find.descendant(
      of: find.byType(CupertinoMenuAnchor),
      matching: find.text('Pull'),
    );
    expect(pullTitle, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CupertinoMenuAnchor),
        matching: find.text('Push'),
      ),
      findsOneWidget,
    );
    // Beide Trainings lassen sich überspringen; gemeint ist der Eintrag
    // direkt unter der Überschrift „Pull“.
    final skips = find.text('Überspringen');
    expect(skips, findsNWidgets(2));
    final pullTop = tester.getRect(pullTitle).bottom;
    final below = [
      for (var i = 0; i < 2; i++)
        if (tester.getRect(skips.at(i)).top >= pullTop) skips.at(i),
    ]..sort((a, b) => tester.getRect(a).top.compareTo(tester.getRect(b).top));
    expect(below, isNotEmpty);

    await tester.tap(below.first);
    await settle(tester);
    expect(reports, [('Pull', ScheduledTrainingChoice.skip)]);
  });
}
