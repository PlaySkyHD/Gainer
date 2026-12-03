import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import '../core/kennung_finder.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

WorkoutBlock _bench(List<LoggedSet> sets, {String source = 'bench'}) =>
    WorkoutBlock(
      workoutExerciseId: 'block-$source',
      sourceExerciseId: source,
      exerciseNameSnapshot: source == 'bench' ? 'Bankdrücken' : 'Kniebeuge',
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: sets,
    );

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create();
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<void> pumpSummary(WidgetTester tester, String workoutId) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: WorkoutSummaryScreen(
          repository: harness.repository,
          workoutId: workoutId,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets(
    'Zusammenfassung zeigt Sätze, Wiederholungen, Volumen und besten Satz',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final workout = await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Push',
          start: DateTime.utc(2026, 10, 17, 8),
          end: DateTime.utc(2026, 10, 17, 9),
          blocks: [
            _bench(const [
              LoggedSet(setId: 's1', weightKg: 20, repetitions: 6),
            ]),
          ],
        ),
      );

      await pumpSummary(tester, workout!.workoutId);

      expect(find.text('Stark gemacht!'), findsOneWidget);
      expect(find.text('Dein 1. Training · 1. diese Woche'), findsOneWidget);
      expect(find.text('Push'), findsOneWidget);
      expect(find.textContaining('· 1 h'), findsOneWidget);
      // Kennzahlen als Anzeigen (Spec 4.2): je Kennung und Zahl ein
      // Element für VoiceOver.
      expect(find.bySemanticsLabel('Volumen, 120 Kilogramm'), findsOneWidget);
      expect(find.bySemanticsLabel('Sätze, 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Wiederholungen, 6'), findsOneWidget);
      final volume = tester.widget<GainerReadout>(
        find.byKey(const ValueKey('summary-volume')),
      );
      expect((volume.value, volume.unit), ('120', 'kg'));
      expect(findKennung('Volumen'), findsOneWidget);
      expect(find.text('Bester Satz'), findsOneWidget);
      expect(find.text('Bankdrücken'), findsOneWidget);
      expect(find.text('20 kg × 6'), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets('die Einheit aus „Persönliche Daten“ gilt auch hier (#424)', (
    tester,
  ) async {
    await tester.runAsync(harness.dispose);
    active.dispose();
    harness = (await tester.runAsync(
      () => TrainingHarness.create(personalData: true),
    ))!;
    active = ActiveWorkoutController(harness.repository);
    // Lokal stand früher kg; das Profil sagt lbs.
    await tester.runAsync(
      () => harness.store.writeSyncMetadata('trainingPreferences', {
        'weightUnit': 'kg',
      }),
    );
    await tester.runAsync(
      () => harness.personalData!.save(
        const UserProfile(weightUnit: WeightUnit.lbs),
        {UserProfileField.weightUnit},
      ),
    );
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push',
        start: DateTime.utc(2026, 10, 17, 8),
        end: DateTime.utc(2026, 10, 17, 9),
        blocks: [
          _bench(const [LoggedSet(setId: 's1', weightKg: 20, repetitions: 6)]),
        ],
      ),
    );

    await pumpSummary(tester, workout!.workoutId);

    // 120 kg × 2,20462 = 264,6 lbs.
    final volume = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('summary-volume')),
    );
    expect((volume.value, volume.unit), ('265', 'lbs'));
    expect(volume.semanticsLabel, '265 Pfund');
    expect(find.textContaining('lbs'), findsWidgets);
  });

  testWidgets('Volumen wird mit Tausenderpunkt und ohne Nachkomma gezeigt', (
    tester,
  ) async {
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Schwer',
        start: DateTime.utc(2026, 10, 17, 8),
        end: DateTime.utc(2026, 10, 17, 9),
        blocks: [
          _bench(const [
            LoggedSet(setId: 's1', weightKg: 4000, repetitions: 1),
            LoggedSet(setId: 's2', weightKg: 4000, repetitions: 1),
            LoggedSet(setId: 's3', weightKg: 4345.5, repetitions: 1),
          ]),
        ],
      ),
    );

    await pumpSummary(tester, workout!.workoutId);

    final volume = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('summary-volume')),
    );
    expect((volume.value, volume.unit), ('12.346', 'kg'));
    expect(volume.semanticsLabel, '12.346 Kilogramm');
  });

  testWidgets('neuer 1RM-Rekord wird hervorgehoben', (tester) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Beine A',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          _bench(const [
            LoggedSet(setId: 'o1', weightKg: 125, repetitions: 6),
          ], source: 'squat'),
        ],
      ),
    );
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Beine B',
        start: DateTime.utc(2026, 10, 17, 8),
        end: DateTime.utc(2026, 10, 17, 9),
        blocks: [
          _bench(const [
            LoggedSet(setId: 'n1', weightKg: 130, repetitions: 6),
          ], source: 'squat'),
        ],
      ),
    );

    await pumpSummary(tester, workout!.workoutId);

    expect(find.text('Kniebeuge: Neuer Rekord: 1RM 156 kg'), findsOneWidget);
  });

  testWidgets('Wochenzähler zählt Trainings insgesamt und in der Woche', (
    tester,
  ) async {
    for (final start in [
      DateTime.utc(2026, 10, 2, 8),
      DateTime.utc(2026, 10, 13, 8),
    ]) {
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Früher',
          start: start,
          end: start.add(const Duration(hours: 1)),
          blocks: [
            _bench(const [LoggedSet(setId: 'p', weightKg: 40, repetitions: 5)]),
          ],
        ),
      );
    }
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push',
        start: DateTime.utc(2026, 10, 17, 8),
        end: DateTime.utc(2026, 10, 17, 9),
        blocks: [
          _bench(const [LoggedSet(setId: 's', weightKg: 40, repetitions: 5)]),
        ],
      ),
    );

    await pumpSummary(tester, workout!.workoutId);

    expect(find.text('Dein 3. Training · 2. diese Woche'), findsOneWidget);
  });

  testWidgets('Training über Mitternacht zählt für die Woche des Starts', (
    tester,
  ) async {
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Spät',
        // Sonntag 23:30 bis Montag 00:20 Ortszeit.
        start: DateTime(2026, 10, 18, 23, 30).toUtc(),
        end: DateTime(2026, 10, 19, 0, 20).toUtc(),
        blocks: [
          _bench(const [LoggedSet(setId: 's', weightKg: 40, repetitions: 5)]),
        ],
      ),
    );

    await pumpSummary(tester, workout!.workoutId);

    expect(find.text('Dein 1. Training · 1. diese Woche'), findsOneWidget);
  });

  testWidgets('Training fortsetzen öffnet das Training ohne Endzeit', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _bench(const [LoggedSet(setId: 's', weightKg: 20, repetitions: 6)]),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    await tester.tap(find.text('Beenden'));
    await settle(tester);
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);

    await tester.tap(find.text('Noch nicht fertig? Training fortsetzen'));
    await settle(tester);

    expect((await storedWorkout(tester, harness, id))!.endedAtUtc, isNull);
    expect(find.byType(WorkoutSummaryScreen), findsNothing);
    expect(find.byType(WorkoutScreen), findsOneWidget);
    expect(find.text('Beenden'), findsOneWidget);
  });

  testWidgets('Fortsetzen meldet ein bereits aktives Training verständlich', (
    tester,
  ) async {
    final finished = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Früher',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          _bench(const [LoggedSet(setId: 'p', weightKg: 40, repetitions: 5)]),
        ],
      ),
    );
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Aktiv',
        start: DateTime.utc(2026, 10, 17, 8),
      ),
    );

    await pumpSummary(tester, finished!.workoutId);
    await tester.tap(find.text('Noch nicht fertig? Training fortsetzen'));
    await settle(tester);

    expect(
      find.textContaining('Ein anderes Training ist bereits aktiv'),
      findsOneWidget,
    );
    expect(
      (await storedWorkout(tester, harness, finished.workoutId))!.endedAtUtc,
      isNotNull,
    );
  });

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(320, 568), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    testWidgets('„Fertig“ steht ohne Scrollen fest unten '
        '(${size.width.toInt()} pt, Textgröße $scale)', (tester) async {
      final workout = await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Ganzkörper A',
          start: DateTime.utc(2026, 10, 17, 8),
          end: DateTime.utc(2026, 10, 17, 9),
          blocks: [
            _bench(const [
              LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
              LoggedSet(setId: 's2', weightKg: 80, repetitions: 7),
            ]),
            _bench(const [
              LoggedSet(setId: 'k1', weightKg: 100, repetitions: 5),
            ], source: 'squat'),
          ],
        ),
      );
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: WorkoutSummaryScreen(
            repository: harness.repository,
            workoutId: workout!.workoutId,
          ),
        ),
      );
      await settle(tester);

      final done = find.byKey(const ValueKey('summary-done'));
      expect(done.hitTestable(), findsOneWidget);
      final rect = tester.getRect(done);
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      expect(rect.top, greaterThanOrEqualTo(0));
      // Der Inhalt scrollt darüber; die Taste bleibt beim Scrollen stehen.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await settle(tester);
      expect(tester.getRect(done), rect);
      expect(tester.takeException(), isNull);

      await tester.tap(done);
      await settle(tester);
      expect(find.byType(WorkoutSummaryScreen), findsNothing);
    });
  }
}
