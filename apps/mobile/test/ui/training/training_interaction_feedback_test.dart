import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/cardio_block_sheet.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/plan_entry_editor_sheet.dart';
import 'package:gainer_mobile/ui/features/training/reorder_blocks_sheet.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_text_sheet.dart';

import '../core/kennung_finder.dart';
import 'exercise_catalog_test_support.dart';
import 'rest_timer_test_support.dart';
import 'training_plans_test_support.dart' show usePhoneSize;
import 'training_test_support.dart';

/// Zeichnet Haptik über den Plattformkanal auf.
class _Haptics {
  _Haptics(WidgetTester tester) {
    const codec = JSONMethodCodec();
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      SystemChannels.platform.name,
      (message) async {
        final call = codec.decodeMethodCall(message);
        if (call.method == 'HapticFeedback.vibrate') {
          events.add(call.arguments as String);
        }
        return codec.encodeSuccessEnvelope(null);
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        SystemChannels.platform.name,
        null,
      ),
    );
  }

  final events = <String>[];
}

/// Repository, dessen Speichern sich für Tests gezielt fehlschlagen lässt.
class _FailingSaves extends TrainingLogRepository {
  _FailingSaves(TrainingLogRepository base)
    : super(store: base.store, catalog: base.catalog);

  bool failing = false;

  @override
  Future<Workout> saveWorkout(Workout workout) async {
    if (failing) throw StateError('Speicher nicht verfügbar.');
    return super.saveWorkout(workout);
  }
}

Finder _labelled(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

WorkoutBlock _bench(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'b1',
  sourceExerciseId: 'bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

void main() {
  group('Satzerfassung', () {
    late TrainingHarness harness;
    late ActiveWorkoutController activeWorkout;

    setUp(() async {
      harness = await TrainingHarness.create();
      activeWorkout = ActiveWorkoutController(harness.repository);
    });

    tearDown(() async {
      activeWorkout.dispose();
      await harness.dispose();
    });

    Future<String> seed(WidgetTester tester, List<LoggedSet> sets) async {
      final workout = await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Push',
          start: DateTime.utc(2026, 10, 16, 8),
          blocks: [_bench(sets)],
        ),
      );
      await tester.runAsync(activeWorkout.load);
      return workout!.workoutId;
    }

    /// Abgeschlossenes Training davor, damit die Sätze Vorwerte haben. Es
    /// zählt nur, wenn mindestens ein Satz vollständig ist.
    Future<void> seedPrevious(WidgetTester tester, List<LoggedSet> sets) async {
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Push alt',
          start: DateTime.utc(2026, 10, 10, 8),
          end: DateTime.utc(2026, 10, 10, 9),
          blocks: [
            WorkoutBlock(
              workoutExerciseId: 'old',
              sourceExerciseId: 'bench',
              exerciseNameSnapshot: 'Bankdrücken',
              exerciseTypeSnapshot: ExerciseKind.strength,
              sets: sets,
            ),
          ],
        ),
      );
    }

    Future<void> pump(
      WidgetTester tester,
      String id, {
      double textScale = 1,
      TrainingLogRepository? repository,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: WorkoutScreen(
            repository: repository ?? harness.repository,
            activeWorkout: activeWorkout,
            workoutId: id,
          ),
        ),
      );
      await settle(tester);
      // Diese Tests arbeiten mit den Satzzeilen auch erledigter Übungen.
      await expandCompletedBlocks(tester);
    }

    Iterable<String> announced(WidgetTester tester) =>
        tester.takeAnnouncements().map((a) => a.message);

    testWidgets('Vorwert, der den Satz vollständig macht, bestätigt einmal; '
        'ohne vollständigen Satz bestätigt er die Übernahme', (tester) async {
      await seedPrevious(tester, const [
        LoggedSet(setId: 'o1', weightKg: 100, repetitions: 8),
        LoggedSet(setId: 'o2', weightKg: 60),
      ]);
      final id = await seed(tester, const [
        LoggedSet(setId: 's1'),
        LoggedSet(setId: 's2'),
      ]);
      await pump(tester, id);
      announced(tester);

      await tester.tap(_labelled('Satz 1, Vorwert übernehmen'));
      await settle(tester);

      final messages = announced(tester).toList();
      expect(messages, contains('Bankdrücken: Satz 1 erfasst'));
      expect(messages, isNot(contains('Vorwert für Satz 1 übernommen')));
      await finishConfirmation(tester);
      announced(tester);

      await tester.tap(_labelled('Satz 2, Vorwert übernehmen'));
      await settle(tester);
      expect(announced(tester), ['Vorwert für Satz 2 übernommen']);
      await finishConfirmation(tester);
    });

    testWidgets('fehlgeschlagenes Entfernen und Übernehmen bestätigt nicht', (
      tester,
    ) async {
      await seedPrevious(tester, const [
        LoggedSet(setId: 'o1', weightKg: 100, repetitions: 8),
        LoggedSet(setId: 'o2', weightKg: 60),
      ]);
      final repository = _FailingSaves(harness.repository);
      final id = await seed(tester, const [
        LoggedSet(setId: 's1'),
        LoggedSet(setId: 's2'),
      ]);
      await pump(tester, id, repository: repository);
      repository.failing = true;
      announced(tester);

      await tester.tap(_labelled('Satz 2, Vorwert übernehmen'));
      await settle(tester);
      expect(
        announced(tester),
        isNot(contains('Vorwert für Satz 2 übernommen')),
      );

      // Satz 1 ist leer und wird ohne Rückfrage entfernt.
      await tester.tap(_labelled('Satzmenü').first);
      await settle(tester);
      await tester.tap(find.text('Entfernen'));
      await settle(tester);
      expect(find.text('Satz 1 entfernt'), findsNothing);
      expect(announced(tester), isNot(contains('Satz 1 entfernt')));
      expect(find.textContaining('Speichern fehlgeschlagen'), findsOneWidget);
    });

    testWidgets('vollständiger Satz gibt Haptik und Ansage; ohne Vorwert ist '
        'das Satzlabel nur Anzeige, Menüs haben 44 pt', (tester) async {
      final haptics = _Haptics(tester);
      final id = await seed(tester, const [
        LoggedSet(setId: 's1', weightKg: 80),
      ]);
      await pump(tester, id);
      expect(_labelled('Satz 1, erfasst'), findsNothing);
      expect(_labelled('Satz 1'), findsOneWidget);
      expect(_labelled('Satz 1, Vorwert übernehmen'), findsNothing);
      for (final label in ['Satzmenü', 'Übungsmenü']) {
        final size = tester.getSize(_labelled(label).first);
        expect(size.width, greaterThanOrEqualTo(44), reason: label);
        expect(size.height, greaterThanOrEqualTo(44), reason: label);
      }

      await tester.enterText(find.byType(CupertinoTextField).at(1), '8');
      await settle(tester);
      // Erfasst ist der Satz erst mit dem Verlassen des Feldes.
      expect(haptics.events, isNot(contains('HapticFeedbackType.lightImpact')));
      await leaveSetField(tester);

      expect(haptics.events, contains('HapticFeedbackType.lightImpact'));
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains('Bankdrücken: Satz 1 erfasst'),
      );
      expect(_labelled('Satz 1, erfasst'), findsOneWidget);
    });

    testWidgets('Satz mit Werten wird erst nach Rückfrage entfernt', (
      tester,
    ) async {
      final haptics = _Haptics(tester);
      final id = await seed(tester, const [
        LoggedSet(setId: 's1', weightKg: 60, repetitions: 8),
      ]);
      await pump(tester, id);

      await tester.tap(_labelled('Satzmenü'));
      await settle(tester);
      await tester.tap(find.text('Entfernen'));
      await settle(tester);
      expect(find.text('Satz 1 entfernen?'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await settle(tester);
      var stored = await tester.runAsync(
        () => harness.repository.readWorkout(id),
      );
      expect(stored!.exercises.single.sets, hasLength(1));

      await tester.tap(_labelled('Satzmenü'));
      await settle(tester);
      await tester.tap(find.text('Entfernen'));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(GainerStackedDialog<bool>),
          matching: find.text('Entfernen'),
        ),
      );
      await settle(tester);

      expect(find.text('Satz 1 entfernt'), findsOneWidget);
      expect(haptics.events, contains('HapticFeedbackType.mediumImpact'));
      await finishConfirmation(tester);
      stored = await tester.runAsync(() => harness.repository.readWorkout(id));
      expect(stored!.exercises.single.sets, isEmpty);
    });

    testWidgets('Tagebuchzeile ist ein benannter Button mit Aktionen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Legs',
          start: DateTime.utc(2026, 10, 15, 8),
          end: DateTime.utc(2026, 10, 15, 9),
          blocks: [
            _bench(const [
              LoggedSet(setId: 'a', weightKg: 60, repetitions: 8),
              LoggedSet(setId: 'b', weightKg: 60, repetitions: 8),
            ]),
          ],
        ),
      );
      await tester.pumpWidget(
        trainingTestApp(
          home: TrainingHomeScreen(
            repository: harness.repository,
            activeWorkout: activeWorkout,
          ),
        ),
      );
      await settle(tester);

      expect(find.text('2 Sätze · Bankdrücken'), findsOneWidget);
      final node = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              (widget.properties.label?.startsWith('Legs, ') ?? false),
        ),
      );
      expect(node.label, contains('2 Sätze · Bankdrücken'));
      expect(node, isSemantics(isButton: true));
      expect(node.getSemanticsData().customSemanticsActionIds, isNotEmpty);
      semantics.dispose();
    });
  });

  group('Pausentimer', () {
    testWidgets('abgelaufene Pause: Leiste sagt „Pause vorbei“, ±15 s aus', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await tester.pumpWidget(
          trainingTestApp(
            home: Align(
              alignment: Alignment.bottomCenter,
              child: RestTimerBar(controller: controller),
            ),
          ),
        );
        await advanceRestTimer(tester, fixture.clock, 181);
        await tester.pump();

        expect(controller.phase, RestTimerPhase.expired);
        expect(findKennung(restTimerExpiredText), findsOneWidget);
        expect(
          tester.takeAnnouncements().map((a) => a.message),
          contains(restTimerExpiredText),
        );

        await tester.tap(find.byKey(const ValueKey('rest-timer-bar-open')));
        await tester.pumpAndSettle();
        final plus = tester.widget<GainerStepperButton>(
          find.byKey(const ValueKey('rest-timer-sheet-extend')),
        );
        expect(plus.onStep, isNull);
        expect(_labelled('15 Sekunden mehr'), findsOneWidget);
      });
    });

    testWidgets('laufende Pause lässt sich verlängern', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await tester.pumpWidget(
          trainingTestApp(
            home: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showRestTimerSheet(context, controller),
                child: const Text('Öffnen'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Öffnen'));
        await tester.pumpAndSettle();
        final plus = tester.widget<GainerStepperButton>(
          find.byKey(const ValueKey('rest-timer-sheet-extend')),
        );
        expect(plus.onStep, isNotNull);
      });
    });
  });

  group('Ladefehler und Rückfragen', () {
    late TrainingHarness harness;

    setUp(() async {
      harness = await TrainingHarness.create();
    });

    tearDown(() async {
      await harness.dispose();
    });

    testWidgets(
      'Zusammenfassung mit Ladefehler bietet Erneut laden und Fertig',
      (tester) async {
        WorkoutSummaryResult? result;
        await tester.pumpWidget(
          trainingTestApp(
            home: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () async {
                  result = await openWorkoutSummary(
                    context,
                    repository: harness.repository,
                    workoutId: 'fehlt',
                  );
                },
                child: const Text('Öffnen'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Öffnen'));
        await settle(tester);

        expect(
          find.text('Die Zusammenfassung konnte nicht geladen werden.'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('summary-retry')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('summary-retry')));
        await settle(tester);
        expect(find.byKey(const ValueKey('summary-retry')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('summary-close')));
        await settle(tester);
        expect(result, WorkoutSummaryResult.done);
        expect(find.text('Öffnen'), findsOneWidget);
      },
    );

    testWidgets('Notiz-Sheet fragt vor dem Verwerfen geänderter Eingaben', (
      tester,
    ) async {
      String? result = 'unverändert';
      await tester.pumpWidget(
        trainingTestApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () async {
                result = await showWorkoutTextSheet(
                  context: context,
                  title: 'Notiz zum Satz',
                  initialText: '',
                  placeholder: 'Notiz zum Satz',
                  multiline: true,
                );
              },
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(CupertinoTextField), 'Schulter');
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Änderungen verwerfen?'), findsOneWidget);
      await tester.tap(find.text('Weiter bearbeiten'));
      await tester.pumpAndSettle();
      expect(find.text('Schulter'), findsOneWidget);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();
      expect(find.text('Schulter'), findsNothing);
      expect(result, isNull);
    });
  });

  group('Rückfragen in Sheets', () {
    Future<void> openWith(
      WidgetTester tester,
      Future<void> Function(BuildContext context) open,
    ) async {
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => open(context),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
    }

    testWidgets('Eintrag-Editor fragt nach, wenn nur die Notiz geändert ist', (
      tester,
    ) async {
      PlanEntryEdit? result;
      await openWith(tester, (context) async {
        result = await showPlanEntryEditor(
          context,
          entry: const PlanEntry(entryId: 'e1', exerciseId: 'bench'),
          exerciseName: 'Bankdrücken',
          exerciseKind: ExerciseKind.strength,
        );
      });
      await tester.enterText(find.byType(CupertinoTextField), 'Langsam');
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Änderungen verwerfen?'), findsOneWidget);
      await tester.tap(find.text('Weiter bearbeiten'));
      await tester.pumpAndSettle();
      expect(find.text('Langsam'), findsOneWidget);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();
      expect(find.text('Langsam'), findsNothing);
      expect(result, isNull);
    });

    /// Die Wege, ein Sheet ohne Ergebnis zu schließen.
    final closings = <String, Future<void> Function(WidgetTester tester)>{
      'X': (tester) async {
        final close = find.bySemanticsLabel('Schließen');
        await tester.ensureVisible(close);
        await tester.pumpAndSettle();
        await tester.tap(close);
      },
      // Am Rand: Das Cardio-Sheet füllt fast die ganze Höhe.
      'Hintergrund': (tester) => tester.tapAt(const Offset(2, 2)),
      'Zurück': (tester) => tester.binding.handlePopRoute(),
    };
    final question = find.text('Änderungen verwerfen?');
    final done = find.text('Fertig');

    Future<void> tapInSheet(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    /// Schließt über [close], bearbeitet erst weiter und verwirft dann.
    Future<void> expectAsksBeforeClosing(
      WidgetTester tester,
      Future<void> Function(WidgetTester tester) close,
    ) async {
      await close(tester);
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await tester.tap(find.text('Weiter bearbeiten'));
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(done, findsOneWidget);

      await close(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();
      expect(done, findsNothing);
    }

    Future<void> expectClosesDirectly(
      WidgetTester tester,
      Future<void> Function(WidgetTester tester) close,
    ) async {
      expect(done, findsOneWidget);
      await close(tester);
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(done, findsNothing);
    }

    /// Öffnet den Eintrag-Editor; die Rückgabe liefert die Ergebnisse, null
    /// für „ohne Übernahme geschlossen“.
    Future<List<PlanEntryEdit?>> openEntry(
      WidgetTester tester, {
      String? supersetId,
    }) async {
      final results = <PlanEntryEdit?>[];
      await openWith(tester, (context) async {
        results.add(
          await showPlanEntryEditor(
            context,
            entry: PlanEntry(
              entryId: 'e1',
              exerciseId: 'bench',
              supersetId: supersetId,
            ),
            exerciseName: 'Bankdrücken',
            exerciseKind: ExerciseKind.strength,
          ),
        );
      });
      return results;
    }

    Future<List<CardioBlockEdit?>> openCardio(
      WidgetTester tester, {
      required bool isNew,
    }) async {
      final results = <CardioBlockEdit?>[];
      await openWith(tester, (context) async {
        results.add(
          await showCardioBlockEditor(
            context,
            block: newPlanCardioBlock('cb-1'),
            isNew: isNew,
            templates: const [],
          ),
        );
      });
      return results;
    }

    for (final MapEntry(key: way, value: close) in closings.entries) {
      testWidgets('Eintrag-Editor, $way: fragt nur nach Änderungen', (
        tester,
      ) async {
        final unchanged = await openEntry(tester);
        await expectClosesDirectly(tester, close);
        expect(unchanged, [null]);

        final changed = await openEntry(tester);
        await tester.enterText(find.byType(CupertinoTextField), 'Langsam');
        await tester.pumpAndSettle();
        await expectAsksBeforeClosing(tester, close);
        expect(changed, [null]);
      });

      for (final isNew in [true, false]) {
        final kind = isNew ? 'neuer' : 'bestehender';
        testWidgets('Cardio-Block, $kind, $way: fragt nur nach Änderungen', (
          tester,
        ) async {
          final unchanged = await openCardio(tester, isNew: isNew);
          await expectClosesDirectly(tester, close);
          expect(unchanged, [null]);

          final changed = await openCardio(tester, isNew: isNew);
          await tapInSheet(tester, find.text(CardioBlockKind.cooldown.label));
          await expectAsksBeforeClosing(tester, close);
          expect(changed, [null]);
        });
      }
    }

    testWidgets('Cardio-Block: ungültiger Bereich zählt als Änderung', (
      tester,
    ) async {
      final results = await openCardio(tester, isNew: true);
      await tapInSheet(tester, find.text('Bereich'));
      await tester.enterText(
        find
            .descendant(
              of: find.byKey(const ValueKey('cardio-block-range')),
              matching: find.byType(CupertinoTextField),
            )
            .first,
        '150',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cardio-zone-error')), findsOneWidget);
      await expectAsksBeforeClosing(tester, closings['X']!);
      expect(results, [null]);
    });

    testWidgets('Übernehmen und Entfernen schließen ohne Rückfrage', (
      tester,
    ) async {
      final entry = await openEntry(tester, supersetId: 's1');
      await tester.enterText(find.byType(CupertinoTextField), 'Langsam');
      await tapInSheet(tester, find.text('Superset lösen'));
      expect(question, findsNothing);
      expect(entry.single?.unlinkSuperset, isTrue);
      expect(entry.single?.entry?.notes, 'Langsam');

      final noted = await openEntry(tester);
      await tester.enterText(find.byType(CupertinoTextField), 'Langsam');
      await tapInSheet(tester, done);
      expect(question, findsNothing);
      expect(noted.single?.entry?.notes, 'Langsam');

      final removedEntry = await openEntry(tester);
      await tester.enterText(find.byType(CupertinoTextField), 'Langsam');
      await tapInSheet(tester, find.text('Entfernen'));
      expect(question, findsNothing);
      expect(removedEntry, [isNotNull]);
      expect(removedEntry.single?.entry, isNull);

      final block = await openCardio(tester, isNew: true);
      await tapInSheet(tester, done);
      expect(question, findsNothing);
      expect(block.single?.block, newPlanCardioBlock('cb-1'));

      final removedBlock = await openCardio(tester, isNew: false);
      await tapInSheet(tester, find.text(CardioBlockKind.cooldown.label));
      await tapInSheet(tester, find.text('Entfernen'));
      expect(question, findsNothing);
      expect(removedBlock, [isNotNull]);
      expect(removedBlock.single?.block, isNull);
    });

    testWidgets('Umordnen: Wischen fragt nach Änderungen nach', (tester) async {
      List<String>? result = const ['unverändert'];
      await openWith(tester, (context) async {
        result = await showReorderItemsSheet(
          context,
          items: const [
            (id: 'a', name: 'Bankdrücken'),
            (id: 'b', name: 'Kniebeuge'),
          ],
          removalNote: 'wird entfernt.',
          emptyNote: 'Leer.',
        );
      });
      Future<void> swipeDown() async {
        await tester.drag(find.text('Übungen anordnen'), const Offset(0, 500));
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byType(GainerDeleteMinusButton).first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(GainerStackedDialog<bool>),
          matching: find.text('Entfernen'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bankdrücken'), findsNothing);

      await swipeDown();
      expect(find.text('Änderungen verwerfen?'), findsOneWidget);
      await tester.tap(find.text('Weiter bearbeiten'));
      await tester.pumpAndSettle();
      expect(find.text('Übungen anordnen'), findsOneWidget);
      expect(find.text('Kniebeuge'), findsOneWidget);

      await swipeDown();
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();
      expect(find.text('Übungen anordnen'), findsNothing);
      expect(result, isNull);
    });

    testWidgets('Umordnen ohne Änderung schließt beim Wischen direkt', (
      tester,
    ) async {
      await openWith(tester, (context) async {
        await showReorderItemsSheet(
          context,
          items: const [(id: 'a', name: 'Bankdrücken')],
          removalNote: 'wird entfernt.',
          emptyNote: 'Leer.',
        );
      });
      await tester.drag(find.text('Übungen anordnen'), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.text('Änderungen verwerfen?'), findsNothing);
      expect(find.text('Übungen anordnen'), findsNothing);
    });
  });

  group('Übungseditor', () {
    testWidgets('Zurück mit Änderung fragt nach, ohne Änderung nicht', (
      tester,
    ) async {
      final harness = await tester.runAsync(CatalogHarness.create);
      addTearDown(() => tester.runAsync(harness!.dispose));
      usePhoneSize(tester);
      await tester.pumpWidget(
        catalogHost(
          buildRoute: (_) =>
              ExerciseEditorScreen(repository: harness!.repository),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-under-test')));
      await settle(tester);

      expect(find.text('Körpergewicht'), findsOneWidget);
      expect(find.text('Zusatzgewicht-Faktor'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('exercise-name')),
        'Landmine Press',
      );
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Ungespeicherte Änderungen'), findsOneWidget);
      // Wie die Kopftaste und der Planeditor: „Sichern“, nicht „Speichern“.
      Finder inLeaveDialog(String label) => find.descendant(
        of: find.byWidgetPredicate((w) => w is GainerStackedDialog),
        matching: find.text(label),
      );
      for (final label in ['Sichern', 'Verwerfen', 'Abbrechen']) {
        expect(inLeaveDialog(label), findsOneWidget, reason: label);
      }
      expect(inLeaveDialog('Speichern'), findsNothing);
      await tester.tap(find.text('Abbrechen').last);
      await settle(tester);
      expect(find.byType(ExerciseEditorScreen), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('exercise-name')), '');
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Ungespeicherte Änderungen'), findsNothing);
      expect(find.byType(ExerciseEditorScreen), findsNothing);
    });
  });
}
