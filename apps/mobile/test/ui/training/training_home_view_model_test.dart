import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_home_view_model.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController activeWorkout;
  late TrainingHomeViewModel viewModel;

  setUp(() async {
    harness = await TrainingHarness.create();
    activeWorkout = ActiveWorkoutController(harness.repository);
    viewModel = TrainingHomeViewModel(
      repository: harness.repository,
      activeWorkout: activeWorkout,
      cardio: CardioRepository(store: harness.store),
    );
  });

  tearDown(() async {
    viewModel.dispose();
    activeWorkout.dispose();
    await harness.dispose();
  });

  test(
    'fehlgeschlagenes Löschen eines Trainings bleibt als Meldung stehen',
    () async {
      await harness.seedWorkout(
        title: 'Legs',
        start: DateTime(2026, 10, 15, 18).toUtc(),
        end: DateTime(2026, 10, 15, 19).toUtc(),
      );
      await viewModel.loadDiary();

      // Eine unbekannte ID lässt das Speichern der Löschung scheitern.
      await viewModel.deleteWorkout('unbekannt');

      expect(
        viewModel.errorMessage,
        'Das Training konnte nicht gelöscht werden.',
      );
      expect(viewModel.diary, hasLength(1));
    },
  );

  test(
    'fehlgeschlagenes Löschen einer Cardio-Einheit bleibt als Meldung stehen',
    () async {
      await viewModel.loadDiary();

      await viewModel.deleteCardio('unbekannt');

      expect(
        viewModel.errorMessage,
        'Die Cardio-Einheit konnte nicht gelöscht werden.',
      );
    },
  );

  group('Karte „Heute“ im Tagebuch', () {
    /// Zyklus Push → Pause; heute (Samstag) ist [todaySlotIndex] dran.
    Future<String> seedRhythm({int todaySlotIndex = 0}) async {
      final push = await seedPlan(harness, name: 'Push');
      await harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [
          TrainingScheduleSlot(planId: push.planId),
          const TrainingScheduleSlot(),
        ],
        todaySlotIndex: todaySlotIndex,
      );
      return push.planId;
    }

    test('erscheint bei offen geplantem Training', () async {
      await seedRhythm();
      await viewModel.loadDiary();

      final today = viewModel.openToday;
      expect(today, isNotNull);
      expect(today!.day(today.today).trainings.single.isOpen, isTrue);
    });

    test('fehlt ohne Rhythmus und am Ruhetag', () async {
      await viewModel.loadDiary();
      expect(viewModel.openToday, isNull);

      await seedRhythm(todaySlotIndex: 1);
      await viewModel.loadDiary();
      expect(viewModel.projection?.schedule, isNotNull);
      expect(viewModel.openToday, isNull);
    });

    test(
      'fehlt bei laufendem Training und verschwindet nach dem Beenden',
      () async {
        final planId = await seedRhythm();
        await viewModel.loadDiary();
        expect(viewModel.openToday, isNotNull);

        final workout = await harness.repository.startFromPlan(planId);
        await activeWorkout.load();
        await pumpEventQueue();
        expect(viewModel.openToday, isNull);

        harness.now = harness.now.add(const Duration(hours: 1));
        await harness.repository.finishWorkout(workout.workoutId);
        await activeWorkout.load();
        await pumpEventQueue();

        // Das Beenden lädt die Vorschau über das aktive Training neu: heute
        // erledigt, kein zweites „Starten“.
        expect(activeWorkout.active, isNull);
        expect(viewModel.projection, isNotNull);
        expect(viewModel.openToday, isNull);
      },
    );
  });
}
