import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/plan_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/starter_plans_screen.dart';
import 'package:gainer_mobile/ui/features/training/training_plans_section.dart';

import '../../support/starter_catalog.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

const _adopt = ValueKey('starter-plans-adopt');

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController activeWorkout;
  late StarterCatalog catalog;

  setUp(() async {
    catalog = StarterCatalog();
    harness = await TrainingHarness.create(catalog: catalog);
    activeWorkout = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    activeWorkout.dispose();
    await harness.dispose();
  });

  /// Öffnet die Seite über den Einstieg unter „Pläne“.
  Future<void> openPage(
    WidgetTester tester, {
    double textScale = 1,
    Size? size,
  }) async {
    usePhoneSize(tester);
    if (size != null) tester.view.physicalSize = size;
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: GainerScaffold(
          title: 'Training',
          children: [
            TrainingPlansSection(
              repository: harness.repository,
              activeWorkout: activeWorkout,
            ),
          ],
        ),
      ),
    );
    await settle(tester);
    final entry = find.byKey(const ValueKey('training-plans-starter'));
    await scrollIntoView(tester, entry);
    await tester.tap(entry);
    await settle(tester);
    expect(find.byType(StarterPlansScreen), findsOneWidget);
  }

  Future<List<String>?> planNames(WidgetTester tester) => tester.runAsync(
    () async => [
      for (final plan in await harness.repository.readPlans()) plan.name,
    ],
  );

  bool adoptEnabled(WidgetTester tester) =>
      tester.widget<GainerPillButton>(find.byKey(_adopt)).onPressed != null;

  testWidgets('Doppeltipp übernimmt das gewählte Programm genau einmal', (
    tester,
  ) async {
    await openPage(tester);
    await tester.tap(
      find.byKey(const ValueKey('starter-program-pushPullLegs')),
    );
    await tester.pump();

    await tester.tap(find.byKey(_adopt));
    await tester.tap(find.byKey(_adopt), warnIfMissed: false);
    await settle(tester);

    expect(find.byType(StarterPlansScreen), findsNothing);
    expect(find.text('Startplan übernommen'), findsOneWidget);
    await finishConfirmation(tester);
    expect(await planNames(tester), ['Push', 'Pull', 'Beine']);
    // Die Planliste zeigt die neuen Pläne ohne erneutes Öffnen.
    expect(find.text('Pull'), findsWidgets);
  });

  testWidgets('Fehler bleibt auf der Seite, ein neuer Versuch gelingt', (
    tester,
  ) async {
    await openPage(tester);
    await tester.runAsync(
      () => harness.database.customStatement(
        "CREATE TRIGGER fail_insert BEFORE INSERT ON local_outbox WHEN "
        "NEW.aggregate_type = 'training-schedule' "
        "BEGIN SELECT RAISE(ABORT, 'kaputt'); END",
      ),
    );

    await tester.tap(find.byKey(_adopt));
    await settle(tester);

    expect(find.byType(StarterPlansScreen), findsOneWidget);
    expect(find.byType(GainerErrorText), findsOneWidget);
    expect(await planNames(tester), isEmpty);

    await tester.runAsync(
      () => harness.database.customStatement('DROP TRIGGER fail_insert'),
    );
    await tester.tap(find.byKey(_adopt));
    await settle(tester);
    await finishConfirmation(tester);
    expect(await planNames(tester), hasLength(2));
  });

  testWidgets('ohne Katalog gesperrt, nach „Erneut laden“ frei', (
    tester,
  ) async {
    catalog.cached = false;
    await openPage(tester);
    expect(adoptEnabled(tester), isFalse);

    catalog.online = true;
    await tester.tap(find.byKey(const ValueKey('starter-plans-retry')));
    await settle(tester);

    expect(find.byKey(const ValueKey('starter-plans-retry')), findsNothing);
    expect(adoptEnabled(tester), isTrue);
  });

  testWidgets('sagt vorher, dass ein vorhandener Rhythmus bleibt', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final own = await seedPlan(harness, name: 'Eigener');
      await harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: [TrainingScheduleSlot(planId: own.planId)],
      );
    });
    await openPage(tester);

    expect(find.text('Dein Rhythmus bleibt unverändert.'), findsOneWidget);
    expect(find.text('Pläne übernehmen'), findsOneWidget);
  });

  testWidgets('„Selbst zusammenstellen“ kommt nach einem neuen Plan zurück', (
    tester,
  ) async {
    await openPage(tester);
    await tester.tap(find.byKey(const ValueKey('starter-plans-own')));
    await settle(tester);
    expect(find.byType(PlanEditorScreen), findsOneWidget);

    // Ohne neuen Plan bleibt die Auswahl offen.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(tester);
    expect(find.byType(StarterPlansScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('starter-plans-own')));
    await settle(tester);
    await tester.runAsync(() => seedPlan(harness, name: 'Eigener'));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(tester);
    expect(find.byType(StarterPlansScreen), findsNothing);
  });

  testWidgets('VoiceOver nennt Tage, Auswahl und Position', (tester) async {
    final semantics = tester.ensureSemantics();
    await openPage(tester);

    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Ganzkörper, 2 bis 3 Tage, 1 von 3'),
      ),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Push / Pull / Beine, 3 bis 6 Tage, 3 von 3'),
      ),
      isSemantics(isSelected: false, isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('320 pt bei Textgröße 2: nichts läuft über, Tasten erreichbar', (
    tester,
  ) async {
    await openPage(tester, textScale: 2, size: const Size(320, 568));

    expect(tester.takeException(), isNull);
    final own = find.byKey(const ValueKey('starter-plans-own'));
    await tester.ensureVisible(own);
    await tester.pumpAndSettle();
    expect(own.hitTestable(), findsOneWidget);
    final adopt = find.byKey(_adopt);
    await tester.ensureVisible(adopt);
    await tester.pumpAndSettle();
    await tester.tap(adopt);
    await settle(tester);
    await finishConfirmation(tester);
    expect(await planNames(tester), hasLength(2));
  });

  testWidgets('Golden: Startplan wählen', tags: 'golden', (tester) async {
    await openPage(tester);
    await expectLater(
      find.byType(StarterPlansScreen),
      matchesGoldenFile('goldens/starter_plans_light.png'),
    );
  });
}
