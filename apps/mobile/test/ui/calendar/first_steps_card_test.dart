import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/onboarding/first_steps.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/calendar/first_steps_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_view_model.dart';
import 'package:gainer_mobile/ui/features/training/starter_plans_screen.dart';

import '../../support/personal_data_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

const _profile = UserProfile(
  birthDate: '1990-05-14',
  heightCm: 178,
  sex: ProfileSex.male,
);

final _card = find.byKey(const ValueKey('first-steps-card'));
final _hint = find.byKey(const ValueKey('personal-data-hint'));

Finder _step(FirstStep step) =>
    find.byKey(ValueKey('first-steps-${step.name}'));

void main() {
  late CalendarHarness harness;
  late PersonalData personalData;
  late FirstSteps firstSteps;
  late ChangeNotifier refresh;
  var goalEditors = 0;
  var checkIns = <String>[];

  /// Übersicht eines neuen Kontos nach dem ersten Pull; [before] legt danach
  /// Daten an.
  Future<void> pump(
    WidgetTester tester, {
    Future<void> Function()? before,
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    goalEditors = 0;
    checkIns = [];
    harness = await createCalendarHarness(tester);
    refresh = ChangeNotifier();
    addTearDown(refresh.dispose);
    await tester.runAsync(() async {
      firstSteps = harness.firstSteps();
      personalData = personalDataFor(harness.training.store, now: calendarNow);
      await firstSteps.onSyncFinished(pulled: true);
      await personalData.onSyncFinished(pulled: true);
      await before?.call();
    });
    addTearDown(() => tester.runAsync(personalData.dispose));
    await pumpCalendar(
      tester,
      harness,
      textScale: textScale,
      refresh: refresh,
      onOpenCheckInDay: checkIns.add,
      onboarding: CalendarOnboarding(
        personalData: personalData,
        openPersonalData: () {},
        firstSteps: firstSteps,
        openGoalEditor: () => goalEditors++,
        calculator: EnergyCalculatorFeature(
          nutrition: harness.nutrition,
          body: harness.body,
          personalData: personalData,
        ),
      ),
    );
  }

  /// Ändert Daten wie ein Sync und lädt die Übersicht neu.
  Future<void> change(
    WidgetTester tester,
    Future<void> Function() action,
  ) async {
    await tester.runAsync(action);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    refresh.notifyListeners();
    await settle(tester);
  }

  bool open(WidgetTester tester, FirstStep step) =>
      tester.widget<GainerListRow>(_step(step)).onTap != null;

  testWidgets(
    'steht nur heute und statt der Hinweiskarte; × bringt sie zurück',
    (tester) async {
      await pump(tester);
      expect(_card, findsOneWidget);
      expect(_hint, findsNothing);

      await tester.tap(find.bySemanticsLabel('Vorheriger Tag'));
      await settle(tester);
      expect(_card, findsNothing);
      expect(_hint, findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Nächster Tag'));
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('first-steps-dismiss')));
      await settle(tester);
      expect(_card, findsNothing);
      expect(_hint, findsOneWidget);
      expect(
        await tester.runAsync(
          () => harness.training.store.readSyncMetadata(firstStepsStateKey),
        ),
        'done',
      );
    },
  );

  testWidgets('Haken folgen den Daten; der vierte beendet die Karte', (
    tester,
  ) async {
    await pump(tester);
    for (final step in FirstStep.values) {
      expect(open(tester, step), isTrue, reason: step.name);
    }

    late String planId;
    await change(tester, () async {
      planId = (await harness.plan('Push')).planId;
      await harness.checkIn(calendarToday);
    });
    expect(open(tester, FirstStep.plan), isFalse);
    expect(open(tester, FirstStep.weight), isFalse);

    await change(tester, () => harness.repository.archivePlan(planId));
    expect(open(tester, FirstStep.plan), isTrue);

    await change(tester, () async {
      await harness.plan('Pull');
      await harness.target(from: '2026-10-01');
    });
    expect(_card, findsOneWidget);
    await tester.runAsync(() => saveProfileValues(personalData, _profile));
    await settle(tester);
    expect(_card, findsNothing);
    expect(_hint, findsNothing);
    expect(firstSteps.phase.value, FirstStepsPhase.done);
  });

  testWidgets('beendet sich nicht mit einem veralteten Haken', (tester) async {
    late String planId;
    await pump(
      tester,
      before: () async {
        planId = (await harness.plan('Push')).planId;
        await harness.checkIn(calendarToday);
        await harness.target(from: '2026-10-01');
      },
    );
    // Ein anderer Tab archiviert den Plan; die Übersicht lädt erst beim
    // nächsten Anzeigen neu.
    await tester.runAsync(() async {
      await harness.repository.archivePlan(planId);
      await saveProfileValues(personalData, _profile);
    });
    await settle(tester);

    expect(firstSteps.phase.value, FirstStepsPhase.active);
    expect(open(tester, FirstStep.personalData), isFalse);
    expect(open(tester, FirstStep.plan), isTrue);
  });

  testWidgets('Gewicht und Plan öffnen ihre Wege', (tester) async {
    await pump(tester);
    await tester.tap(_step(FirstStep.weight));
    await settle(tester);
    expect(checkIns, [calendarToday.toIso()]);

    await tester.tap(_step(FirstStep.plan));
    await settle(tester);
    expect(find.byType(StarterPlansScreen), findsOneWidget);
  });

  testWidgets('Ernährungsziel: ohne Körperziel der Zieleditor, sonst der '
      'Rechner', (tester) async {
    await pump(tester);
    await tester.tap(_step(FirstStep.nutritionTarget));
    await settle(tester);
    expect(goalEditors, 1);
    expect(find.byType(EnergyCalculatorSheet), findsNothing);

    await tester.runAsync(
      () => harness.body.activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 84,
        targetWeightKg: 78,
        startDate: calendarToday.toIso(),
        targetDate: null,
      ),
    );
    await tester.tap(_step(FirstStep.nutritionTarget));
    await tester.tap(_step(FirstStep.nutritionTarget), warnIfMissed: false);
    await settle(tester);
    expect(goalEditors, 1);
    expect(find.byType(EnergyCalculatorSheet), findsOneWidget);
  });

  testWidgets('VoiceOver nennt Stand und Zustand der Schritte', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, before: () => harness.checkIn(calendarToday));
    expect(
      find.bySemanticsLabel('Erste Schritte, 1 von 4 erledigt'),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Trainingsplan wählen, offen')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Erstes Gewicht eintragen, erledigt'),
      ),
      isSemantics(isButton: false, hasTapAction: false),
    );
    expect(find.bySemanticsLabel('Erste Schritte ausblenden'), findsOneWidget);
    semantics.dispose();
  });

  for (final scale in [1.4, 1.5, 2.0]) {
    testWidgets('320 pt bei Textgröße $scale läuft nichts über', (
      tester,
    ) async {
      await pump(tester, textScale: scale, size: const Size(320, 568));
      expect(tester.takeException(), isNull);
      expect(_card, findsOneWidget);
    });
  }

  testWidgets('Golden: Erste Schritte', tags: 'golden', (tester) async {
    await pump(tester, before: () => harness.checkIn(calendarToday));
    await expectLater(
      _card,
      matchesGoldenFile('goldens/first_steps_card_light.png'),
    );
  });
}
