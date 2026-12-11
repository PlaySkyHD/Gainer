import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_today_card.dart';
import 'package:gainer_mobile/ui/features/training/workout_elapsed_text.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../core/signal_budget.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Die Harness-Uhr steht auf Samstag, 17.10.2026, 9:00 UTC.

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

  Future<void> pumpPanel(WidgetTester tester) async {
    final projection = await tester.runAsync(
      harness.repository.schedule.readProjection,
    );
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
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
    );
    await settle(tester);
  }

  group('Panel der Übersicht (Spec 9.1)', () {
    testWidgets('Ruhetag: kompakte Zeile ohne Taste', (tester) async {
      await tester.runAsync(() async {
        final pull = await seedPlan(harness, name: 'Pull');
        await saveCycle([null, pull.planId]);
      });
      await pumpPanel(tester);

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
      await pumpPanel(tester);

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
}
