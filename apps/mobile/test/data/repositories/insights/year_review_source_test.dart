import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/training/set_outliers.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../../../domain/insights/year_review_test_support.dart';
import '../../../ui/training/training_test_support.dart' show testId;

const _accountA = '00000000-0000-4000-8000-000000000011';
const _accountB = '00000000-0000-4000-8000-000000000022';

class _NoCatalog implements ExerciseCatalogProvider {
  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() async =>
      const BaseCatalog(exercises: []);
}

/// Alles neu über [database], wie nach einem Neustart der App.
TrainingLogRepository _open(LocalDatabase database, String account) {
  var id = 100;
  return TrainingLogRepository(
    store: LocalSyncStore(database: database, accountId: account),
    catalog: _NoCatalog(),
    ids: () => testId(id++),
    clock: () => _now,
  );
}

var _now = DateTime.utc(2027, 1, 5, 11);

/// Legt ein beendetes Training am Tag [day] des Jahres 2026 an.
Future<Workout> _seed(
  TrainingLogRepository training,
  int day, {
  List<WorkoutBlock> blocks = const [],
}) async {
  _now = noon(day).toUtc();
  final started = await training.startEmpty(title: 'Rücken');
  await training.saveWorkout(started.copyWith(exercises: blocks));
  _now = _now.add(const Duration(hours: 1));
  final finished = await training.finishWorkout(started.workoutId);
  _now = DateTime.utc(2027, 1, 5, 11);
  return finished;
}

/// Neun Sätze mit 10 Wiederholungen und einer mit [odd].
List<WorkoutBlock> _blocksWith(int odd) => [
  WorkoutBlock(
    workoutExerciseId: testId(2),
    sourceExerciseId: testId(3),
    exerciseNameSnapshot: 'Rudern',
    exerciseTypeSnapshot: ExerciseKind.strength,
    sets: [
      for (var i = 0; i < 9; i++) reps(10, kg: 40, id: testId(10 + i)),
      reps(odd, kg: 40, id: testId(30)),
    ],
  ),
];

void main() {
  late LocalDatabase database;
  late TrainingLogRepository training;

  test('Öffnen und Ausblenden melden sich nach dem Speichern und gelten je '
      'Jahr und Konto', () async {
    var handled = 0;
    final source = LocalYearReviewSource(
      training: training,
      onHandled: () => handled++,
    );
    expect(await source.isSeen(2026), isFalse);
    await source.markSeen(2026);
    expect(handled, 1);
    expect(await source.isDismissed(2026), isFalse);
    await source.dismiss(2026);
    expect(handled, 2);

    final reopened = LocalYearReviewSource(
      training: _open(database, _accountA),
    );
    expect(await reopened.isSeen(2026), isTrue);
    expect(await reopened.isSeen(2027), isFalse);
  });

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    training = _open(database, _accountA);
  });
  tearDown(() => database.close());

  LocalYearReviewSource source([TrainingLogRepository? repository]) =>
      LocalYearReviewSource(training: repository ?? training);

  Future<SetOutlier> onlyOpen(YearReviewSource source) async =>
      (await source.read(2026)).openSets.single;

  test('„Stimmt so“ übersteht einen Neustart, „Rückgängig“ auch', () async {
    await _seed(training, 100, blocks: _blocksWith(101));
    final first = source();
    final confirmed = confirmationOf((await onlyOpen(first)).set);

    await first.confirm(2026, confirmed);

    final restarted = source(_open(database, _accountA));
    expect((await restarted.read(2026)).openSets, isEmpty);

    await restarted.revoke(2026, confirmed);

    expect(await onlyOpen(source()), isNotNull);
  });

  test('ein geänderter Wert wird wieder gemeldet', () async {
    final saved = await _seed(training, 100, blocks: _blocksWith(101));
    final reviews = source();
    await reviews.confirm(2026, confirmationOf((await onlyOpen(reviews)).set));

    await training.saveWorkout(saved.copyWith(exercises: _blocksWith(111)));

    expect((await onlyOpen(reviews)).set.repetitions, 111);
  });

  test('meldet gespeicherte Änderungen der Bestätigungen', () async {
    final reviews = source();
    var changes = 0;
    reviews.confirmationChanges.addListener(() => changes++);
    final set = confirmationOf(reps(100, id: testId(1)));

    await reviews.confirm(2026, set);
    expect(changes, 1);
    await reviews.revoke(2026, set);
    expect(changes, 2);
  });

  test('parallele Bestätigungen gehen nicht verloren', () async {
    final reviews = source();

    await Future.wait([
      for (var i = 0; i < 5; i++)
        reviews.confirm(2026, confirmationOf(reps(100 + i, id: testId(i)))),
    ]);

    expect((await reviews.read(2026)).confirmed, hasLength(5));
  });

  test('unlesbare Merker gelten als leer', () async {
    await _seed(training, 100, blocks: _blocksWith(101));
    final reviews = source();
    for (final broken in <Object>[
      'kaputt',
      {'setId': 'x'},
      [
        1,
        {'setId': 3, 'weightKg': 1, 'repetitions': 1},
        {'setId': 'x'},
      ],
    ]) {
      await training.store.writeSyncMetadata(
        yearReviewConfirmedSetsKey(2026),
        broken,
      );
      await training.store.writeSyncMetadata(
        yearReviewDismissedYearKey,
        broken,
      );

      expect((await reviews.read(2026)).openSets, hasLength(1));
      expect(await reviews.isDismissed(2026), isFalse);
    }
  });

  test('ausgeblendet gilt nur für dieses Jahr und ohne Sync', () async {
    final reviews = source();

    await reviews.dismiss(2026);
    await reviews.confirm(2026, confirmationOf(reps(101)));

    expect(await reviews.isDismissed(2026), isTrue);
    expect(await reviews.isDismissed(2027), isFalse);
    expect(await database.select(database.localOutbox).get(), isEmpty);
  });

  test('Bestätigung und Merker gelten nur für das eigene Konto', () async {
    final reviews = source();
    await reviews.dismiss(2026);
    await reviews.confirm(2026, confirmationOf(reps(101)));

    // Jedes Konto hat seine eigene Datenbank.
    final other = LocalDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    final foreign = source(_open(other, _accountB));

    expect(await foreign.isDismissed(2026), isFalse);
    expect((await foreign.read(2026)).confirmed, isEmpty);
    await expectLater(
      source(_open(database, _accountB)).read(2026),
      throwsA(anything),
    );
  });

  test('der Ton ist an, bis er ausgeschaltet wird, und ohne Sync', () async {
    expect(await source().isSoundOn(), isTrue);

    await source().setSoundOn(false);
    expect(await source().isSoundOn(), isFalse);
    expect(await database.select(database.localOutbox).get(), isEmpty);

    await source().setSoundOn(true);
    expect(await source().isSoundOn(), isTrue);
  });

  test('nach einem Schreibfehler gelingt der nächste Versuch', () async {
    final store = _FailingStore(database: database, accountId: _accountA);
    final reviews = source(
      TrainingLogRepository(
        store: store,
        catalog: _NoCatalog(),
        ids: () => testId(1),
        clock: () => DateTime.utc(2027, 1, 5, 11),
      ),
    );
    final set = confirmationOf(reps(101));
    store.failing = true;
    await expectLater(reviews.confirm(2026, set), throwsStateError);

    store.failing = false;

    expect(await reviews.confirm(2026, set), {set});
  });

  test('Trainingstage zählen Krafttrainings und nur das Jahr', () async {
    await _seed(training, 3);
    await _seed(training, 3);
    await _seed(training, 400);

    expect(await source().readTrainingDays(2026), 1);
  });
}

class _FailingStore extends LocalSyncStore {
  _FailingStore({required super.database, required super.accountId});

  bool failing = false;

  @override
  Future<void> writeSyncMetadata(String key, Object? value) => failing
      ? Future.error(StateError('voll'))
      : super.writeSyncMetadata(key, value);
}
