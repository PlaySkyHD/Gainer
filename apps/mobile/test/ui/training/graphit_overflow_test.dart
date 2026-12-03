// Überlauf im Training mit echten Schriften (Spec 4.4, 4.5, 12.1 Punkt 2):
// 320 pt Breite (iPhone SE), Textgröße 2,0 und ein Wert knapp unter der
// Schwelle des jeweiligen Widgets. Geist Mono ist schmaler als die
// Testschrift, Geist proportional; deshalb lädt die Datei die gebündelten
// Schriften.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/compact_training_bar.dart';
import 'package:gainer_mobile/ui/features/training/mobility_timer_controller.dart';
import 'package:gainer_mobile/ui/features/training/mobility_timer_sheet.dart';
import 'package:gainer_mobile/ui/features/training/reorder_blocks_sheet.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

const _stretch = MobilityExercise(
  id: 'm-stretch',
  name: 'Beinbeuger-Dehnung im Stehen mit gestrecktem Bein',
  instructions: 'Beuge dich mit geradem Rücken nach vorn.',
  kind: MobilityKind.stretch,
  regions: ['legs'],
  equipment: 'none',
  perSide: true,
  defaultDurationSeconds: 30,
  catalogVersion: '2026.12.1-mobility',
);

class _Catalog implements MobilityCatalogProvider {
  @override
  bool get lastLoadWasStale => false;

  @override
  Future<List<MobilityExercise>?> readCachedCatalog() async => const [_stretch];

  @override
  Future<List<MobilityExercise>> loadCatalog() async => const [_stretch];
}

const _mobility = MobilityEntry(
  mobilityEntryId: 'stretch',
  mobilityExerciseId: 'm-stretch',
  durationSeconds: 1800,
  perSide: true,
);

/// Übung mit [sets] Sätzen, die ersten [done] mit 102,5 kg × 12 erfasst.
WorkoutBlock _block(
  String id,
  String name, {
  int sets = 3,
  int done = 0,
  String? source,
}) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: source ?? '$id-source',
  exerciseNameSnapshot: name,
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: [
    for (var i = 0; i < sets; i++)
      i < done
          ? LoggedSet(setId: '$id-$i', weightKg: 102.5, repetitions: 12)
          : LoggedSet(setId: '$id-$i'),
  ],
);

/// iPhone SE: 320 × 568 pt.
void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _expectNoOverflow(WidgetTester tester, String where) {
  final error = tester.takeException();
  expect(error, isNull, reason: '$where: $error');
}

void main() {
  setUpAll(loadGainerFonts);

  late TrainingHarness harness;
  late RestTimerFixture fixture;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create(mobilityCatalog: _Catalog());
    fixture = RestTimerFixture();
    active = activeWorkoutWithTimers(harness, fixture);
  });

  tearDown(() async {
    active.dispose();
    fixture.disposeControllers();
    await harness.dispose();
  });

  /// Laufendes Training: Kniebeuge erledigt (zugeklappt), die längste
  /// Übung mit 5 Sätzen, davon 2 erfasst, Rudern offen, dazu ein
  /// Mobilitätseintrag mit 1.800 s je Seite.
  Future<String> seedActive(WidgetTester tester) async {
    final id = await tester.runAsync(() async {
      // Vorwerte aus dem letzten Training: Daraus kommen die Werte in
      // „Als Nächstes“.
      await harness.seedWorkout(
        title: 'Ganzkörper A',
        start: DateTime.utc(2026, 10, 14, 8),
        end: DateTime.utc(2026, 10, 14, 9),
        blocks: [
          _block(
            'previous',
            'Kurzhantel-Schrägbankdrücken',
            sets: 5,
            done: 5,
            source: 'incline-source',
          ),
        ],
      );
      final workout = await harness.seedWorkout(
        title: 'Ganzkörper A mit langem Titel',
        start: DateTime.utc(2026, 10, 17, 8),
        blocks: [
          _block('squat', 'Kniebeuge', done: 3),
          _block('incline', 'Kurzhantel-Schrägbankdrücken', sets: 5, done: 2),
          _block('row', 'Rudern'),
        ],
      );
      await harness.repository.saveWorkout(
        workout.copyWith(mobilityEntries: const [_mobility]),
      );
      await active.load();
      return workout.workoutId;
    });
    return id!;
  }

  Future<void> pumpWorkout(WidgetTester tester, String id, double scale) async {
    _usePhone(tester);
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
  }

  /// Holt jede Zeile des Trainings mit `scrollUntilVisible` ins Bild.
  Future<void> revealAll(WidgetTester tester, String where) async {
    final scrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final targets = <(String, Finder)>[
      ('Meta-Chips', find.byKey(const ValueKey('workout-meta-start'))),
      ('Kniebeuge', find.text('Kniebeuge')),
      ('Langer Name', find.text('Kurzhantel-Schrägbankdrücken')),
      ('Satz 5', find.byType(SetRow).at(4)),
      ('Rudern', find.text('Rudern')),
      ('Satz hinzufügen', find.text('Satz hinzufügen').last),
      ('Mobilität', find.byKey(const ValueKey('mobility-entry-stretch'))),
      ('Mobilität hinzufügen', find.byKey(const ValueKey('mobility-add'))),
    ];
    // Mit erfassten Sätzen springt der Screen zur ersten offenen Übung;
    // geprüft wird von oben.
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    _expectNoOverflow(tester, '$where, oben');
    for (final (label, finder) in targets) {
      await tester.scrollUntilVisible(finder, 120, scrollable: scrollable);
      await tester.pump();
      expect(finder, findsWidgets, reason: label);
      _expectNoOverflow(tester, '$where, $label');
    }
  }

  // Satzzeilen sind bei 1,5 gekappt und stapeln nicht (Spec 4.4); 1,4 liegt
  // knapp darunter.
  for (final scale in [1.4, 2.0]) {
    testWidgets('Training mit Pausenleiste bei $scale', (tester) async {
      final id = await seedActive(tester);
      await pumpWorkout(tester, id, scale);
      _expectNoOverflow(tester, 'Kopf');

      await tester.runAsync(() => active.restTimer!.startShortcut(180));
      await settle(tester);
      expect(find.byType(RestTimerBar), findsOneWidget);
      _expectNoOverflow(tester, 'Pausenleiste');

      await revealAll(tester, 'Pause läuft');
    });
  }

  testWidgets('ohne Pause: „Pause starten“ bei 2,0', (tester) async {
    final id = await seedActive(tester);
    await pumpWorkout(tester, id, 2);
    expect(
      find.byKey(const ValueKey('rest-timer-quick-start')),
      findsOneWidget,
    );
    await revealAll(tester, 'ohne Pause');
  });

  // „Als Nächstes“ steht unter 1,3 als zweite Fokuszahl neben der Restzeit,
  // mit Gewicht und Wiederholungen; ab 1,3 als Zeile unter der Restzeit ohne
  // Werte (R5 E #5).
  for (final (scale, beside) in [(1.29, true), (1.31, false), (2.0, false)]) {
    testWidgets(
      '„Als Nächstes“ bei $scale ${beside ? 'daneben' : 'darunter'}',
      (tester) async {
        final id = await seedActive(tester);
        await pumpWorkout(tester, id, scale);
        await tester.runAsync(() => active.restTimer!.startShortcut(180));
        await settle(tester);

        final next = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              (widget.properties.label ?? '').startsWith('Als Nächstes:'),
        );
        expect(next, findsOneWidget);
        final label = tester.widget<Semantics>(next).properties.label!;
        if (beside) {
          expect(
            label,
            'Als Nächstes: Kurzhantel-Schrägbankdrücken, Satz 3, '
            '102,5 Kilogramm mal 12',
          );
          expect(find.text('102,5 kg × 12'), findsOneWidget);
        } else {
          expect(label, 'Als Nächstes: Kurzhantel-Schrägbankdrücken, Satz 3');
          expect(find.text('102,5 kg × 12'), findsNothing);
        }
        // Daneben: Beide Fokuszahlen beginnen in derselben Zeile; darunter
        // steht die Zeile unter der Restzeit.
        final countdown = tester.getRect(
          find.byKey(const ValueKey('rest-timer-bar-open')),
        );
        final nextRect = tester.getRect(next);
        expect(nextRect.top < countdown.bottom, beside, reason: '$nextRect');
        expect(nextRect.left > countdown.right, beside, reason: '$nextRect');
        _expectNoOverflow(tester, 'Als Nächstes');
      },
    );
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets('Timer-Sheet bereit und laufend bei $scale', (tester) async {
      _usePhone(tester);
      await tester.runAsync(active.load);
      final controller = fixture.controllerFor();
      await tester.runAsync(controller.load);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );
      await tester.pump();
      _expectNoOverflow(tester, 'bereit');

      await tester.runAsync(controller.start);
      await tester.pump();
      _expectNoOverflow(tester, 'laufend');
      expect(find.bySemanticsLabel('Anhalten'), findsWidgets);
    });

    testWidgets('minimiertes Training bei $scale', (tester) async {
      await seedActive(tester);
      _usePhone(tester);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: CupertinoPageScaffold(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: CompactTrainingBar(
                activeWorkout: active,
                repository: harness.repository,
                clock: () => DateTime.utc(2026, 10, 17, 9, 12, 5),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      _expectNoOverflow(tester, 'Leiste');
      expect(find.text('Ganzkörper A mit langem Titel'), findsOneWidget);
    });

    testWidgets('Mobilitätstimer bei $scale', (tester) async {
      _usePhone(tester);
      final controller = MobilityTimerController(
        durationSeconds: 30,
        perSide: true,
        onSideSwitch: () async {},
        onFinished: () async {},
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: CupertinoPageScaffold(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: MobilityTimerSheet(
                name: _stretch.name,
                entry: _mobility,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      _expectNoOverflow(tester, 'Mobilitätstimer');
      controller.pause();
    });

    testWidgets('Zusammenfassung mit Mobilität bei $scale', (tester) async {
      final id = await tester.runAsync(() async {
        final finished = await harness.seedWorkout(
          title: 'Ganzkörper A',
          start: DateTime.utc(2026, 10, 17, 8),
          end: DateTime.utc(2026, 10, 17, 9, 12),
          blocks: [_block('incline', 'Kurzhantel-Schrägbankdrücken', done: 3)],
        );
        await harness.repository.saveWorkout(
          finished.copyWith(mobilityEntries: const [_mobility]),
        );
        return finished.workoutId;
      });
      _usePhone(tester);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: WorkoutSummaryScreen(
            repository: harness.repository,
            workoutId: id!,
          ),
        ),
      );
      await settle(tester);
      _expectNoOverflow(tester, 'Kopf');
      final scrollable = find.byType(Scrollable).first;
      for (final finder in [
        find.byKey(const ValueKey('summary-mobility')),
        find.byKey(const ValueKey('summary-mobility-total')),
        find.byKey(const ValueKey('summary-resume')),
      ]) {
        await tester.scrollUntilVisible(finder, 120, scrollable: scrollable);
        await tester.pump();
        expect(finder, findsOneWidget);
        _expectNoOverflow(tester, '$finder');
      }
    });
  }

  // Kennzahlen der Zusammenfassung: knapp unter der Stapelschwelle (1,3)
  // nebeneinander, ab 1,3 untereinander; beides ohne Überlauf auf 320 pt.
  for (final (scale, rows) in [(1.25, false), (1.3, true), (2.0, true)]) {
    testWidgets('Kennzahlen der Zusammenfassung bei $scale', (tester) async {
      final id = await tester.runAsync(() async {
        final finished = await harness.seedWorkout(
          title: 'Ganzkörper A',
          start: DateTime.utc(2026, 10, 17, 8),
          end: DateTime.utc(2026, 10, 17, 9, 12),
          blocks: [_block('incline', 'Kurzhantel-Schrägbankdrücken', done: 3)],
        );
        return finished.workoutId;
      });
      _usePhone(tester);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: WorkoutSummaryScreen(
            repository: harness.repository,
            workoutId: id!,
          ),
        ),
      );
      await settle(tester);
      final volume = find.byKey(const ValueKey('summary-volume'));
      await tester.scrollUntilVisible(
        volume,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      _expectNoOverflow(tester, 'Kennzahlen');
      final sets = find
          .ancestor(of: findKennung('Sätze'), matching: find.byType(Semantics))
          .first;
      final volumeTop = tester.getRect(volume).top;
      final setsTop = tester.getRect(sets).top;
      // Nebeneinander auf gleicher Höhe, untereinander darunter.
      expect(setsTop > volumeTop + 10, rows);
      expect(tester.getRect(volume).right, lessThanOrEqualTo(320));
    });
  }

  testWidgets('Umordnen-Sheet mit Kopftasten bei 2,0', (tester) async {
    _usePhone(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: 2,
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => showReorderItemsSheet(
              context,
              items: const [
                (id: 'a', name: 'Kurzhantel-Schrägbankdrücken'),
                (id: 'b', name: 'Kniebeuge'),
              ],
              removalNote: 'wird entfernt.',
              emptyNote: 'Leer.',
            ),
            child: const Text('öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Abbrechen'), findsOneWidget);
    expect(find.text('Fertig'), findsOneWidget);
    _expectNoOverflow(tester, 'Umordnen');
  });
}
