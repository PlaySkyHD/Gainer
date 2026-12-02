import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/mobility_timer_controller.dart';
import 'package:gainer_mobile/ui/features/training/mobility_timer_sheet.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../core/kennung_finder.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

// Block „Dehnen & Mobilität“ im Trainingsscreen (Issue #423).

/// Dauer eines Eintrags („30 s je Seite“). Die Anzeige setzt Zahl und Einheit
/// getrennt, deshalb über das Semantik-Label der Dauer.
Finder _duration(String text) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == 'Dauer $text',
);

const _hamstring = MobilityExercise(
  id: 'm-hamstring',
  name: 'Beinbeuger-Dehnung im Stehen mit gestrecktem Bein',
  englishName: 'Hamstring Stretch',
  instructions: 'Beuge dich mit geradem Rücken nach vorn.',
  kind: MobilityKind.stretch,
  regions: ['legs'],
  equipment: 'none',
  perSide: true,
  defaultDurationSeconds: 30,
  catalogVersion: '2026.12.1-mobility',
);
const _wrist = MobilityExercise(
  id: 'm-wrist',
  name: 'Handgelenkkreisen',
  instructions: 'Kreise mit den Handgelenken.',
  kind: MobilityKind.mobility,
  regions: ['arms'],
  equipment: 'none',
  perSide: false,
  defaultDurationSeconds: 60,
  catalogVersion: '2026.12.1-mobility',
);

class _FakeMobilityCatalog implements MobilityCatalogProvider {
  _FakeMobilityCatalog({this.available = true});

  final bool available;

  @override
  bool get lastLoadWasStale => false;

  @override
  Future<List<MobilityExercise>?> readCachedCatalog() async =>
      available ? const [_hamstring, _wrist] : null;

  @override
  Future<List<MobilityExercise>> loadCatalog() async {
    if (!available) throw StateError('offline');
    return const [_hamstring, _wrist];
  }
}

MobilityEntry _entry(String id, MobilityExercise exercise, {int? seconds}) =>
    MobilityEntry(
      mobilityEntryId: id,
      mobilityExerciseId: exercise.id,
      durationSeconds: seconds ?? exercise.defaultDurationSeconds,
      perSide: exercise.perSide,
    );

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  Future<void> setUpHarness({bool catalog = true}) async {
    harness = await TrainingHarness.create(
      mobilityCatalog: _FakeMobilityCatalog(available: catalog),
    );
    active = ActiveWorkoutController(harness.repository);
  }

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<String> seed(
    WidgetTester tester, {
    List<MobilityEntry> entries = const [],
    bool finished = false,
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
        workout!.copyWith(mobilityEntries: entries),
      );
      if (finished) await harness.repository.finishWorkout(id);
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

  testWidgets('Übung aus dem Katalog hinzufügen', (tester) async {
    await setUpHarness();
    final id = await seed(tester);
    await pumpWorkout(tester, id);

    await reveal(tester, find.byKey(const ValueKey('mobility-add')));
    expect(findKennung('Dehnen & Mobilität'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mobility-add')));
    await settle(tester);

    // Segment nach Art, Suche und Region stehen im Auswahl-Sheet.
    expect(
      find.byKey(const ValueKey('mobility-catalog-kind-segment')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('mobility-catalog-region')),
      findsOneWidget,
    );
    await tester.tap(find.text('Mobilität').last);
    await settle(tester);
    expect(
      find.byKey(const ValueKey('mobility-row-m-hamstring')),
      findsNothing,
    );
    await tester.tap(find.text('Dehnen').last);
    await settle(tester);
    await searchPicker(tester, 'hamstring');
    await tester.tap(find.byKey(const ValueKey('mobility-row-m-hamstring')));
    await settle(tester);

    await reveal(tester, _duration('30 s je Seite'));
    expect(find.text(_hamstring.name), findsOneWidget);
    expect(find.text('Gesamt 1 min'), findsOneWidget);
    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.mobilityEntries.single.mobilityExerciseId, _hamstring.id);
    expect(stored.mobilityEntries.single.durationSeconds, 30);
    expect(stored.mobilityEntries.single.perSide, isTrue);
    await finishConfirmation(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stepper ändert um 15 s, Wischen löscht einen Eintrag', (
    tester,
  ) async {
    await setUpHarness();
    final id = await seed(
      tester,
      entries: [_entry('a', _hamstring), _entry('b', _wrist)],
    );
    await pumpWorkout(tester, id);

    const plus = ValueKey('mobility-plus-a');
    await reveal(tester, find.byKey(plus));
    await tester.tap(find.byKey(plus));
    await settle(tester);
    expect(_duration('45 s je Seite'), findsOneWidget);

    await reveal(tester, find.byKey(const ValueKey('mobility-entry-b')));
    await tester.drag(
      find.byKey(const ValueKey('mobility-entry-b')),
      const Offset(-500, 0),
    );
    await settle(tester);

    expect(find.byKey(const ValueKey('mobility-entry-b')), findsNothing);
    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.mobilityEntries, [_entry('a', _hamstring, seconds: 45)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stepper bleibt zwischen 5 und 1.800 s', (tester) async {
    await setUpHarness();
    final id = await seed(
      tester,
      entries: [
        _entry('low', _wrist, seconds: 5),
        _entry('high', _wrist, seconds: 1800),
      ],
    );
    await pumpWorkout(tester, id);

    await reveal(tester, find.byKey(const ValueKey('mobility-entry-high')));
    GainerStepperButton button(String key) =>
        tester.widget<GainerStepperButton>(find.byKey(ValueKey(key)));
    expect(button('mobility-minus-low').onStep, isNull);
    expect(button('mobility-plus-low').onStep, isNotNull);
    expect(button('mobility-plus-high').onStep, isNull);
    expect(_duration('1.800 s'), findsOneWidget);
  });

  testWidgets('ohne Katalog erscheint ein neutraler Name', (tester) async {
    await setUpHarness(catalog: false);
    final id = await seed(tester, entries: [_entry('a', _hamstring)]);
    await pumpWorkout(tester, id);

    await reveal(tester, find.text('Dehn- oder Mobilitätsübung'));
    expect(_duration('30 s je Seite'), findsOneWidget);
  });

  testWidgets('beendetes Training ohne Einträge zeigt keinen Block', (
    tester,
  ) async {
    await setUpHarness();
    final id = await seed(tester, finished: true);
    await pumpWorkout(tester, id);

    await tester.drag(workoutList(), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mobility-block')), findsNothing);
  });

  testWidgets('Timer im Training startet mit der ersten Seite', (tester) async {
    await setUpHarness();
    final id = await seed(tester, entries: [_entry('a', _hamstring)]);
    await pumpWorkout(tester, id);

    await reveal(tester, find.byKey(const ValueKey('mobility-timer-a')));
    await tester.tap(find.byKey(const ValueKey('mobility-timer-a')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(findKennung('Seite 1 von 2'), findsOneWidget);
    expect(find.text('0:30'), findsOneWidget);
    // Der Pausentimer des Trainings bleibt unberührt.
    expect(active.restTimer, isNull);

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is GainerToolbarButton &&
            widget.semanticLabel == 'Schließen',
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(findKennung('Seite 1 von 2'), findsNothing);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Textgröße $scale ohne Überlauf', (tester) async {
      await setUpHarness();
      final id = await seed(
        tester,
        entries: [_entry('a', _hamstring, seconds: 1800), _entry('b', _wrist)],
      );
      await pumpWorkout(tester, id, textScale: scale);

      for (final key in [
        'mobility-entry-a',
        'mobility-plus-a',
        'mobility-entry-b',
        'mobility-add',
      ]) {
        await reveal(tester, find.byKey(ValueKey(key)));
        expect(find.byKey(ValueKey(key)), findsOneWidget);
      }
      expect(_duration('1.800 s je Seite'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Timer-Sheet bei Textgröße 2 ohne Überlauf', (tester) async {
    await setUpHarness();
    usePhoneSize(tester);
    final controller = MobilityTimerController(
      durationSeconds: 30,
      perSide: true,
      onSideSwitch: () async {},
      onFinished: () async {},
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: 2,
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: MobilityTimerSheet(
              name: _hamstring.name,
              entry: _entry('a', _hamstring),
              controller: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(findKennung('Seite 1 von 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.pause();
  });
}
