import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import 'training_test_support.dart';

// Mobilitätseinträge im WorkoutViewModel: Speichern über das Repository mit
// Outbox-Eintrag, Werte aus dem Katalog, Grenzen (Issue #423).

const _hamstring = MobilityExercise(
  id: 'm-hamstring',
  name: 'Beinbeuger-Dehnung',
  instructions: 'Beuge dich mit geradem Rücken nach vorn.',
  kind: MobilityKind.stretch,
  regions: ['legs'],
  equipment: 'none',
  perSide: true,
  defaultDurationSeconds: 30,
  catalogVersion: '2026.12.1-mobility',
);

class _Catalog implements MobilityCatalogProvider {
  _Catalog({this.cached = const [_hamstring]});

  final List<MobilityExercise>? cached;
  int networkLoads = 0;

  @override
  bool get lastLoadWasStale => false;

  @override
  Future<List<MobilityExercise>?> readCachedCatalog() async => cached;

  @override
  Future<List<MobilityExercise>> loadCatalog() async {
    networkLoads++;
    throw StateError('offline');
  }
}

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController activeWorkout;
  late _Catalog catalog;
  late String workoutId;

  Future<void> setUpWith(_Catalog provider) async {
    catalog = provider;
    harness = await TrainingHarness.create(mobilityCatalog: provider);
    activeWorkout = ActiveWorkoutController(harness.repository);
    final workout = await harness.seedWorkout(
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 8),
    );
    workoutId = workout.workoutId;
  }

  tearDown(() async {
    activeWorkout.dispose();
    await harness.dispose();
  });

  Future<WorkoutViewModel> loaded() async {
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: activeWorkout,
      workoutId: workoutId,
    );
    addTearDown(model.dispose);
    await model.load();
    return model;
  }

  test(
    'Hinzufügen kopiert Dauer und „je Seite“ und landet in der Outbox',
    () async {
      await setUpWith(_Catalog());
      final model = await loaded();

      await model.addMobilityExercise(_hamstring);

      final stored = await harness.repository.readWorkout(workoutId);
      final entry = stored!.mobilityEntries.single;
      expect(entry.mobilityExerciseId, _hamstring.id);
      expect(entry.durationSeconds, 30);
      expect(entry.perSide, isTrue);
      expect(model.mobilityNameFor(entry), 'Beinbeuger-Dehnung');
      final outbox = await harness.store.readOutbox(aggregateType: 'workout');
      final body = outbox.last.body! as Map;
      expect((body['mobilityEntries'] as List).single, entry.toJson());
    },
  );

  test('Stepper begrenzt auf 5 bis 1.800 s, Entfernen löscht', () async {
    await setUpWith(_Catalog());
    final model = await loaded();
    await model.addMobilityExercise(_hamstring);
    final id = model.workout!.mobilityEntries.single.mobilityEntryId;

    await model.stepMobilityDuration(id, mobilityDurationStepSeconds);
    expect(model.workout!.mobilityEntries.single.durationSeconds, 45);
    for (var i = 0; i < 5; i++) {
      await model.stepMobilityDuration(id, -mobilityDurationStepSeconds);
    }
    expect(model.workout!.mobilityEntries.single.durationSeconds, 5);
    for (var i = 0; i < 130; i++) {
      await model.stepMobilityDuration(id, mobilityDurationStepSeconds);
    }
    expect(model.workout!.mobilityEntries.single.durationSeconds, 1800);

    expect(await model.removeMobilityEntry(id), isTrue);
    final stored = await harness.repository.readWorkout(workoutId);
    expect(stored!.mobilityEntries, isEmpty);
  });

  test('höchstens 50 Einträge', () async {
    await setUpWith(_Catalog());
    final model = await loaded();
    for (var i = 0; i < 50; i++) {
      expect(await model.addMobilityExercise(_hamstring), isTrue);
    }

    expect(await model.addMobilityExercise(_hamstring), isFalse);
    expect(model.workout!.mobilityEntries, hasLength(50));
    expect(model.canAddMobilityEntry, isFalse);
    expect(model.errorMessage, isNull);
  });

  test('ohne Katalog ein neutraler Name, ohne Fehler', () async {
    await setUpWith(_Catalog(cached: null));
    final model = await loaded();
    await model.addMobilityExercise(_hamstring);
    final reloaded = await loaded();

    expect(catalog.networkLoads, 1);
    expect(
      reloaded.mobilityNameFor(reloaded.workout!.mobilityEntries.single),
      'Dehn- oder Mobilitätsübung',
    );
    expect(reloaded.errorMessage, isNull);
  });
}
