import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import 'set_outlier_hint_test_support.dart';
import 'training_test_support.dart';

/// Hinweise auf auffällige Sätze im laufenden Training (#1334).
void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;
  late FailingConfirmations source;
  late String workoutId;

  Future<void> start(DateTime at) async {
    final workout = await harness.seedWorkout(
      title: 'Push',
      start: at,
      blocks: [
        benchWith(const [
          LoggedSet(setId: 'set-0', weightKg: 80),
          LoggedSet(setId: 'set-1'),
        ]),
      ],
    );
    workoutId = workout.workoutId;
    await active.load();
  }

  setUp(() async {
    harness = await TrainingHarness.create();
    active = ActiveWorkoutController(harness.repository);
    source = FailingConfirmations(harness);
    await seedUsualBench(harness);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<WorkoutViewModel> open({YearReviewSource? confirmations}) async {
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: active,
      workoutId: workoutId,
      setConfirmations: confirmations ?? source,
    );
    addTearDown(model.dispose);
    await model.load();
    return model;
  }

  Future<void> type(WorkoutViewModel model, List<int> values) async {
    for (final value in values) {
      await model.setRepetitions('bench', 'set-0', value, typing: true);
    }
  }

  test('erst mit dem Abschluss der Eingabe, auch beim Ändern', () async {
    await start(DateTime.utc(2026, 10, 17, 8));
    final model = await open();

    await type(model, [8, 88]);
    expect(model.openOutlierOf('set-0'), isNull);
    model.settleSet('set-0');
    expect(model.openOutlierOf('set-0')?.usualRepetitions, 8);

    // Zwischenstände ändern den Hinweis nicht, der fertige Wert schon.
    await type(model, [8]);
    expect(model.openOutlierOf('set-0'), isNotNull);
    model.settleSet('set-0');
    expect(model.openOutlierOf('set-0'), isNull);

    await model.setWeight('bench', 'set-0', 8, typing: true);
    expect(model.openOutlierOf('set-0'), isNull);
    // Im Hintergrund ist die Eingabe abgeschlossen.
    model.settlePending();
    expect(model.openOutlierOf('set-0')?.usualWeightKg, 80);
  });

  test('„Stimmt so“ gilt nur für diese Werte, auch nach Neuladen', () async {
    await start(DateTime.utc(2026, 10, 17, 8));
    final model = await open();
    await model.setRepetitions('bench', 'set-0', 88);

    await model.confirmOutlier('set-0');
    expect(model.openOutlierOf('set-0'), isNull);
    // Neue Quelle und neues ViewModel wie nach einem Neustart.
    final reopened = await open(
      confirmations: LocalYearReviewSource(training: harness.repository),
    );
    expect(reopened.openOutlierOf('set-0'), isNull);

    await reopened.setRepetitions('bench', 'set-0', 80);
    expect(reopened.openOutlierOf('set-0'), isNotNull);
  });

  test('gescheitertes Speichern lässt Hinweis und Satz stehen', () async {
    await start(DateTime.utc(2026, 10, 17, 8));
    final model = await open();
    await model.setRepetitions('bench', 'set-0', 88);
    source.fails = true;

    await model.confirmOutlier('set-0');
    final open0 = model.openOutlierOf('set-0')!;
    expect(model.confirmFailuresOf(open0), 1);
    expect(model.workout!.exercises.single.sets.first.repetitions, 88);

    source.fails = false;
    await model.confirmOutlier('set-0');
    expect(model.openOutlierOf('set-0'), isNull);
  });

  test('Training an Silvester: der Rückblick des Starttags fragt nicht '
      'erneut, und seine Antworten gelten im offenen Training', () async {
    await start(DateTime(2026, 12, 31, 23, 30).toUtc());
    final model = await open();
    await model.setRepetitions('bench', 'set-0', 88);
    await model.setWeight('bench', 'set-1', 800);
    await model.setRepetitions('bench', 'set-1', 8);

    await model.confirmOutlier('set-0');
    harness.now = DateTime(2027, 1, 1, 0, 30).toUtc();
    final finished = model.workout!.copyWith(endedAtUtc: () => harness.now);
    await harness.repository.saveWorkout(finished);

    final review = (await source.read(2026)).openSets.single;
    expect(review.set.setId, 'set-1');
    expect(model.openOutlierOf('set-1'), isNotNull);
    await source.confirm(2026, confirmationOf(review.set));
    await pumpEventQueue();
    expect(model.openOutlierOf('set-1'), isNull);
  });

  test('Startdatum ins Vorjahr: Bestätigungen des alten Jahres gelten auch '
      'bei einem Lesefehler nicht weiter', () async {
    await start(DateTime(2027, 1, 1, 12).toUtc());
    harness.now = DateTime(2027, 1, 1, 13).toUtc();
    final model = await open();
    await model.setRepetitions('bench', 'set-0', 88);
    await model.confirmOutlier('set-0');
    expect(model.openOutlierOf('set-0'), isNull);

    source.readFails = true;
    // Im selben Jahr bleibt die schon gelesene Bestätigung gültig.
    await model.setStartedAt(DateTime(2027, 1, 1, 11));
    expect(model.openOutlierOf('set-0'), isNull);
    await model.setStartedAt(DateTime(2026, 12, 31, 12));
    expect(model.openOutlierOf('set-0'), isNotNull);

    source.readFails = false;
    await model.setStartedAt(DateTime(2027, 1, 1, 12));
    expect(model.openOutlierOf('set-0'), isNull);
  });

  test('ohne Quelle (Uhr, Sperrbildschirm) kein Hinweis', () async {
    await start(DateTime.utc(2026, 10, 17, 8));
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: active,
      workoutId: workoutId,
    );
    addTearDown(model.dispose);
    await model.load();
    await model.setRepetitions('bench', 'set-0', 88);
    expect(model.openOutlierOf('set-0'), isNull);
  });
}
