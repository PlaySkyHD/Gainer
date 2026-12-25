import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/repositories/training/training_schedule_repository.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/week_streak.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_validation.dart';

const _account = '00000000-0000-4000-8000-000000000007';

String _testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

class _NoCatalog implements ExerciseCatalogProvider {
  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() async =>
      const BaseCatalog(exercises: []);
}

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late TrainingLogRepository training;
  late TrainingScheduleRepository repository;
  var id = 100;
  // Samstag, 17.10.2026, mittags in jeder üblichen Zeitzone.
  var now = DateTime.utc(2026, 10, 17, 11);

  setUp(() {
    id = 100;
    now = DateTime.utc(2026, 10, 17, 11);
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _account);
    training = TrainingLogRepository(
      store: store,
      catalog: _NoCatalog(),
      ids: () => _testId(id++),
      clock: () => now,
    );
    repository = training.schedule;
  });

  tearDown(() => database.close());

  Future<TrainingPlanModel> plan(String name) => training.createPlan(
    TrainingPlanModel(
      planId: training.newId(),
      name: name,
      previousValueSource: PreviousValueSource.exercise,
    ),
  );

  Future<List<LocalMutation>> scheduleOutbox() =>
      store.readOutbox(aggregateType: trainingScheduleAggregateType);

  /// Tut so, als hätte der Server den aktuellen Stand in [version] bestätigt.
  Future<void> markSynced(int version) async {
    final schedule = (await repository.read())!;
    await database.delete(database.localOutbox).go();
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: trainingScheduleAggregateType,
            aggregateId: schedule.scheduleId,
            envelopeJson: serverEnvelope(
              aggregateId: schedule.scheduleId,
              snapshot: schedule.toJson(),
              version: version,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );
  }

  test('creates a cycle with today as the chosen slot', () async {
    final push = await plan('Push');
    final pull = await plan('Pull');
    final saved = await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [
        TrainingScheduleSlot(planId: push.planId),
        TrainingScheduleSlot(planId: pull.planId),
        const TrainingScheduleSlot.rest(),
      ],
      todaySlotIndex: 1,
    );

    expect(repository.today(), LocalDay(2026, 10, 17));
    expect(saved.validFrom, LocalDay(2026, 10, 17));
    expect(saved.anchorDate, LocalDay(2026, 10, 16));
    expect(await repository.read(), isNotNull);
    final outbox = await scheduleOutbox();
    expect(outbox, hasLength(1));
    expect(outbox.single.operation, LocalMutationOperation.create);
    expect(outbox.single.baseVersion, 0);
    expect(
      SyncPayloadCodec.serverOperation(
        outbox.single,
        outbox.single.body! as Map<String, dynamic>,
      ),
      'saveTrainingSchedule',
    );

    final projection = await repository.readProjection();
    expect(
      projection.day(repository.today()).effective.single.planName,
      'Pull',
    );
  });

  test('rejects rest days only and unknown plans', () async {
    await plan('Push');
    await expectLater(
      repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: const [TrainingScheduleSlot.rest()],
      ),
      throwsA(isA<WorkoutValidationException>()),
    );
    await expectLater(
      repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [
          TrainingScheduleSlot(planId: (await plan('Pull')).planId),
          const TrainingScheduleSlot(planId: 'unbekannt'),
        ],
      ),
      throwsA(isA<WorkoutValidationException>()),
    );
    expect(await repository.read(), isNull);
    expect(await scheduleOutbox(), isEmpty);
  });

  test(
    'offline: skip today and move tomorrow coalesce into one entry',
    () async {
      final push = await plan('Push');
      final pull = await plan('Pull');
      await repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [
          TrainingScheduleSlot(planId: push.planId),
          TrainingScheduleSlot(planId: pull.planId),
          const TrainingScheduleSlot.rest(),
        ],
      );
      await markSynced(4);

      final today = repository.today();
      var projection = await repository.readProjection();
      await repository.applyAction(
        projection.day(today).trainings.single,
        const ScheduleAction.skip(),
      );
      projection = await repository.readProjection();
      final tomorrow = projection.day(today.addDays(1)).trainings.single;
      await repository.applyAction(
        tomorrow,
        ScheduleAction.moveSingle(today.addDays(2)),
      );

      final outbox = await scheduleOutbox();
      expect(outbox, hasLength(1));
      expect(outbox.single.operation, LocalMutationOperation.update);
      expect(outbox.single.baseVersion, 4);
      final body = outbox.single.body! as Map<String, dynamic>;
      final payload =
          SyncPayloadCodec.serverPayload(outbox.single, body, 4)!
              as Map<String, Object?>;
      expect(payload['exceptions'], [
        {'date': today.toIso(), 'planId': push.planId, 'movedToDate': null},
        {
          'date': today.addDays(1).toIso(),
          'planId': pull.planId,
          'movedToDate': today.addDays(2).toIso(),
        },
      ]);

      projection = await repository.readProjection();
      expect(
        projection.day(today).trainings.single.status,
        ScheduledTrainingStatus.skipped,
      );
      expect(
        projection.day(today.addDays(2)).effective.map((t) => t.planName),
        ['Pull'],
      );
      final envelope = await store.readAggregate(
        trainingScheduleAggregateType,
        body['scheduleId'] as String,
      );
      expect(envelope!.syncState, LocalSyncState.pending);
      expect(envelope.serverVersion, 4);
    },
  );

  test('schedule mutation waits for an unsent plan', () async {
    final push = await plan('Push');
    await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [TrainingScheduleSlot(planId: push.planId)],
    );
    final mutation = (await scheduleOutbox()).single;
    expect(SyncPayloadCodec.referencedAggregateIds(mutation), {push.planId});
  });

  test(
    'changing the rhythm resets valid-from, shifts and exceptions',
    () async {
      final push = await plan('Push');
      final pull = await plan('Pull');
      await repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [
          TrainingScheduleSlot(planId: push.planId),
          TrainingScheduleSlot(planId: pull.planId),
        ],
      );
      var projection = await repository.readProjection();
      await repository.applyAction(
        projection.day(repository.today()).trainings.single,
        const ScheduleAction.shiftRhythm(1),
      );
      expect((await repository.read())!.shifts, hasLength(1));

      now = now.add(const Duration(days: 2));
      final changed = await repository.saveRhythm(
        mode: TrainingScheduleMode.weekly,
        slots: [
          TrainingScheduleSlot(planId: pull.planId),
          for (var i = 0; i < 6; i++) const TrainingScheduleSlot.rest(),
        ],
      );
      expect(changed.validFrom, LocalDay(2026, 10, 19));
      expect(changed.shifts, isEmpty);
      expect(changed.exceptions, isEmpty);
      expect(changed.anchorDate, isNull);
      expect(await scheduleOutbox(), hasLength(1));
      projection = await repository.readProjection();
      expect(projection.day(LocalDay(2026, 10, 18)).trainings, isEmpty);
    },
  );

  test('saving an unchanged rhythm writes nothing', () async {
    final push = await plan('Push');
    final slots = [
      TrainingScheduleSlot(planId: push.planId),
      const TrainingScheduleSlot.rest(),
    ];
    final first = await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: slots,
    );
    await markSynced(1);
    final again = await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: slots,
    );
    expect(again.scheduleId, first.scheduleId);
    expect(await scheduleOutbox(), isEmpty);
  });

  test('deleting a never sent schedule discards it completely', () async {
    final push = await plan('Push');
    await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [TrainingScheduleSlot(planId: push.planId)],
    );
    await repository.delete();
    expect(await repository.read(), isNull);
    expect(await scheduleOutbox(), isEmpty);
    expect(await store.readAggregates(trainingScheduleAggregateType), isEmpty);
  });

  test('deleting a synced schedule queues a delete and hides it', () async {
    final push = await plan('Push');
    final first = await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [TrainingScheduleSlot(planId: push.planId)],
    );
    await markSynced(3);
    await repository.delete();

    expect(await repository.read(), isNull);
    final outbox = (await scheduleOutbox()).single;
    expect(outbox.operation, LocalMutationOperation.delete);
    expect(
      SyncPayloadCodec.serverOperation(
        outbox,
        outbox.body! as Map<String, dynamic>,
      ),
      'deleteTrainingSchedule',
    );
    expect(
      SyncPayloadCodec.serverPayload(
        outbox,
        outbox.body! as Map<String, dynamic>,
        3,
      ),
      {'scheduleId': first.scheduleId, 'baseVersion': 3},
    );
    final projection = await repository.readProjection();
    expect(projection.schedule, isNull);

    // Ein neuer Rhythmus behält die ID (höchstens einer je Nutzer).
    final next = await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [TrainingScheduleSlot(planId: push.planId)],
    );
    expect(next.scheduleId, first.scheduleId);
    expect((await repository.read())!.scheduleId, first.scheduleId);
  });

  test('a finished workout from the plan marks today as done', () async {
    final push = await plan('Push');
    await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [
        TrainingScheduleSlot(planId: push.planId),
        const TrainingScheduleSlot.rest(),
      ],
    );
    final workout = await training.startFromPlan(push.planId);
    now = now.add(const Duration(minutes: 50));
    await training.finishWorkout(workout.workoutId);

    final projection = await repository.readProjection();
    expect(
      projection.day(repository.today()).trainings.single.status,
      ScheduledTrainingStatus.done,
    );

    await training.deleteWorkout(workout.workoutId);
    final afterDelete = await repository.readProjection();
    expect(
      afterDelete.day(repository.today()).trainings.single.status,
      ScheduledTrainingStatus.planned,
    );
  });

  test('an action that is not allowed is rejected', () async {
    final push = await plan('Push');
    await repository.saveRhythm(
      mode: TrainingScheduleMode.weekly,
      slots: List.filled(7, TrainingScheduleSlot(planId: push.planId)),
    );
    final projection = await repository.readProjection();
    final result = await repository.applyAction(
      projection.day(repository.today()).trainings.single,
      const ScheduleAction.shiftRhythm(1),
    );
    expect(result.applied, isFalse);
    expect(await scheduleOutbox(), hasLength(1));
  });

  test(
    'save after an unsent delete keeps the id and replaces the delete',
    () async {
      final push = await plan('Push');
      final first = await repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [TrainingScheduleSlot(planId: push.planId)],
      );
      await markSynced(3);
      await repository.delete();
      expect(
        (await scheduleOutbox()).single.operation,
        LocalMutationOperation.delete,
      );

      final next = await repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [
          TrainingScheduleSlot(planId: push.planId),
          const TrainingScheduleSlot.rest(),
        ],
      );

      expect(next.scheduleId, first.scheduleId);
      final outbox = (await scheduleOutbox()).single;
      expect(outbox.operation, LocalMutationOperation.update);
      expect(outbox.baseVersion, 3);
      final body = outbox.body! as Map<String, dynamic>;
      expect(body.containsKey('deletedAtUtc'), isFalse);
      expect(
        SyncPayloadCodec.serverOperation(outbox, body),
        'saveTrainingSchedule',
      );
      expect((await repository.read())!.slots, hasLength(2));
      expect(
        await store.readAggregates(trainingScheduleAggregateType),
        hasLength(1),
      );
    },
  );

  test('save after a confirmed delete reuses the id on the tombstone version', () async {
    const id = '00000000-0000-4000-8000-000000000999';
    // Löschmarke, wie sie der Sync nach dem Tombstone in Version 5 hinterlässt.
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: trainingScheduleAggregateType,
            aggregateId: id,
            envelopeJson: serverEnvelope(
              aggregateId: id,
              snapshot: {'deletedAtUtc': '2026-10-16T10:00:00.000Z'},
              version: 5,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );
    expect(await repository.read(), isNull);
    final push = await plan('Push');

    final saved = await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [TrainingScheduleSlot(planId: push.planId)],
    );

    expect(saved.scheduleId, id);
    final outbox = (await scheduleOutbox()).single;
    expect(outbox.aggregateId, id);
    expect(outbox.operation, LocalMutationOperation.update);
    expect(outbox.baseVersion, 5);
    expect((await repository.read())!.scheduleId, id);
  });

  test('saving a shifted cycle with unchanged slots keeps shifts and '
      'exceptions', () async {
    final push = await plan('Push');
    final pull = await plan('Pull');
    final slots = [
      TrainingScheduleSlot(planId: push.planId),
      TrainingScheduleSlot(planId: pull.planId),
      const TrainingScheduleSlot.rest(),
    ];
    await repository.saveRhythm(mode: TrainingScheduleMode.cycle, slots: slots);
    var projection = await repository.readProjection();
    await repository.applyAction(
      projection.day(repository.today()).trainings.single,
      const ScheduleAction.shiftRhythm(1),
    );
    projection = await repository.readProjection();
    final tomorrow = repository.today().addDays(1);
    await repository.applyAction(
      projection.day(tomorrow.addDays(1)).trainings.single,
      const ScheduleAction.skip(),
    );
    final before = (await repository.read())!;
    await markSynced(2);

    // Der Editor zeigt heute (pausiert) den Slot vor dem nächsten Training.
    final index = before.effectiveCycleIndex(repository.today())!;
    final again = await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: slots,
      todaySlotIndex: index,
    );

    expect(await scheduleOutbox(), isEmpty);
    expect(again.toJson(), before.toJson());
    expect(again.shifts, hasLength(1));
    expect(again.exceptions, hasLength(1));
  });

  test('a stale action is not possible and writes nothing', () async {
    final push = await plan('Push');
    await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [
        TrainingScheduleSlot(planId: push.planId),
        const TrainingScheduleSlot.rest(),
      ],
    );
    await markSynced(1);
    final stale = (await repository.readProjection())
        .day(repository.today())
        .trainings
        .single;

    final first = await repository.applyAction(
      stale,
      const ScheduleAction.skip(),
    );
    expect(first.applied, isTrue);
    expect(await scheduleOutbox(), hasLength(1));

    // Zweites Überspringen mit dem alten Stand: nicht mehr möglich.
    final second = await repository.applyAction(
      stale,
      const ScheduleAction.skip(),
    );
    expect(second.applied, isFalse);
    expect(second.message, ScheduleActionResult.notPossibleMessage);
    final outbox = (await scheduleOutbox()).single;
    final body = outbox.body! as Map<String, dynamic>;
    expect(body['exceptions'], hasLength(1));

    // Inzwischen erledigt: Verschieben ist nicht mehr möglich.
    await repository.applyAction(
      (await repository.readProjection())
          .day(repository.today())
          .trainings
          .single,
      const ScheduleAction.undo(),
    );
    final workout = await training.startFromPlan(push.planId);
    now = now.add(const Duration(minutes: 30));
    await training.finishWorkout(workout.workoutId);
    final third = await repository.applyAction(
      stale,
      ScheduleAction.moveSingle(repository.today().addDays(1)),
    );
    expect(third.applied, isFalse);
    expect((await repository.read())!.exceptions, isEmpty);
  });

  test('saving compacts old history', () async {
    final push = await plan('Push');
    await repository.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [
        TrainingScheduleSlot(planId: push.planId),
        const TrainingScheduleSlot.rest(),
      ],
    );
    final today = repository.today();
    // Zwei Jahre später: alte Ausnahmen und Verschiebungen fallen weg.
    final old = (await repository.read())!
        .skip(today, push.planId)
        .shiftRhythm(today.addDays(2), 1);
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: trainingScheduleAggregateType,
            aggregateId: old.scheduleId,
            envelopeJson: serverEnvelope(
              aggregateId: old.scheduleId,
              snapshot: old.toJson(),
              version: 2,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );
    await database.delete(database.localOutbox).go();
    now = now.add(const Duration(days: 730));

    final projection = await repository.readProjection();
    final day = [
      repository.today(),
      repository.today().addDays(1),
    ].firstWhere((date) => projection.day(date).trainings.isNotEmpty);
    final result = await repository.applyAction(
      projection.day(day).trainings.single,
      const ScheduleAction.skip(),
    );

    expect(result.applied, isTrue);
    final saved = result.schedule!;
    expect(saved.shifts, isEmpty);
    expect(saved.exceptions, hasLength(1));
    expect(saved.exceptions.single.date, day);
    expect(saved.anchorDate, old.anchorDate!.addDays(1));
  });

  group('Reihenfolge', () {
    Future<List<TrainingScheduleSlot>> abc() async => [
      for (final name in ['A', 'B', 'C'])
        TrainingScheduleSlot(planId: (await plan(name)).planId),
    ];

    Future<void> train(String planId) async {
      final workout = await training.startFromPlan(planId);
      now = now.add(const Duration(hours: 1));
      await training.finishWorkout(workout.workoutId);
      now = now.add(const Duration(minutes: 5));
    }

    test('saves a sequence and syncs pointer and goal', () async {
      final slots = await abc();
      final saved = await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
        weeklyGoal: 3,
      );
      expect(saved.anchorDate, isNull);
      expect(saved.weeklyGoal, 3);
      expect(saved.nextPlanId, isNull);
      final outbox = await scheduleOutbox();
      final payload =
          SyncPayloadCodec.serverPayload(
                outbox.single,
                outbox.single.body! as Map<String, dynamic>,
                0,
              )!
              as Map<String, Object?>;
      expect(payload['mode'], 'sequence');
      expect(payload['anchorDate'], isNull);
      expect(payload['weeklyGoal'], 3);
      expect(payload['nextPlanId'], isNull);

      final projection = await repository.readProjection();
      expect(projection.nextInSequence(), slots.first.planId);
      expect(projection.day(repository.today()).trainings, isEmpty);
    });

    test('rejects duplicates, rest days and a goal out of range', () async {
      final slots = await abc();
      for (final invalid in [
        [slots[0], slots[0]],
        [slots[0], const TrainingScheduleSlot.rest()],
      ]) {
        await expectLater(
          repository.saveRhythm(
            mode: TrainingScheduleMode.sequence,
            slots: invalid,
          ),
          throwsA(isA<WorkoutValidationException>()),
        );
      }
      await expectLater(
        repository.saveRhythm(
          mode: TrainingScheduleMode.sequence,
          slots: slots,
          weeklyGoal: 8,
        ),
        throwsA(isA<WorkoutValidationException>()),
      );
      expect(await scheduleOutbox(), isEmpty);
    });

    test('changing only goal or next plan keeps valid from', () async {
      final slots = await abc();
      final first = await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
      );
      now = now.add(const Duration(days: 3));
      final changed = await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
        weeklyGoal: 2,
        nextPlanId: slots[2].planId,
      );
      expect(changed.validFrom, first.validFrom);
      expect(changed.weeklyGoal, 2);
      expect(changed.nextPlanId, slots[2].planId);
      expect(changed.nextSetAtUtc, now);
      // Unverändert gespeichert: nichts Neues in der Outbox.
      final before = (await scheduleOutbox()).single.body;
      await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
        weeklyGoal: 2,
      );
      expect((await scheduleOutbox()).single.body, before);
    });

    test('re-pinning a superseded pointer from the editor works', () async {
      final slots = await abc();
      final [a, b, c] = [for (final slot in slots) slot.planId!];
      await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
        nextPlanId: a,
      );
      now = now.add(const Duration(minutes: 1));
      await train(b);
      expect((await repository.readProjection()).nextInSequence(), c);

      await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
        nextPlanId: a,
      );
      expect((await repository.readProjection()).nextInSequence(), a);
    });

    test('new order without the pinned plan drops the pointer', () async {
      final slots = await abc();
      await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
        nextPlanId: slots[2].planId,
      );
      final saved = await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: [slots[1], slots[0]],
      );
      expect(saved.nextPlanId, isNull);
      expect(saved.nextSetAtUtc, isNull);
    });

    test('skip and set next follow finished workouts of any age', () async {
      final slots = await abc();
      final [a, b, c] = [for (final slot in slots) slot.planId!];
      await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
      );
      await markSynced(2);
      await train(a);
      // Lange Pause: das Training aus A liegt 90 Tage zurück.
      now = now.add(const Duration(days: 90));
      var projection = await repository.readProjection();
      expect(projection.nextInSequence(), b);

      final validFrom = (await repository.read())!.validFrom;
      var result = await repository.applySequenceAction(SequenceAction.skip(b));
      expect(result.applied, isTrue);
      expect(result.schedule!.nextPlanId, c);
      expect(result.schedule!.validFrom, validFrom);
      expect((await repository.readProjection()).nextInSequence(), c);

      // Veralteter Stand: B ist nicht mehr dran.
      result = await repository.applySequenceAction(SequenceAction.skip(b));
      expect(result.applied, isFalse);

      result = await repository.applySequenceAction(SequenceAction.setNext(a));
      expect(result.schedule!.nextPlanId, a);
      final outbox = await scheduleOutbox();
      expect(outbox, hasLength(1));
      expect(outbox.single.baseVersion, 2);

      now = now.add(const Duration(minutes: 1));
      await train(b);
      projection = await repository.readProjection();
      expect(projection.nextInSequence(), c);
    });

    test('set next refuses an archived plan', () async {
      final slots = await abc();
      await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
      );
      final archived = (await training.readPlan(slots[1].planId!))!;
      await training.archivePlan(archived.planId);
      final result = await repository.applySequenceAction(
        SequenceAction.setNext(archived.planId),
      );
      expect(result.applied, isFalse);
    });

    test('switching to a cycle drops pointer and goal', () async {
      final slots = await abc();
      await repository.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: slots,
        weeklyGoal: 4,
        nextPlanId: slots[1].planId,
      );
      final cycle = await repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: slots,
      );
      expect(cycle.nextPlanId, isNull);
      expect(cycle.weeklyGoal, isNull);
      expect(cycle.toJson()['weeklyGoal'], isNull);
    });
  });

  group('Pausen', () {
    final today = LocalDay(2026, 10, 17);
    TrainingBreak pause(int from, int through) => TrainingBreak(
      from: today.addDays(from),
      through: today.addDays(through),
    );

    Future<List<TrainingBreak>> stored() async =>
        (await repository.read())!.continuity.breaks;

    setUp(() async {
      final push = await plan('Push');
      await repository.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [TrainingScheduleSlot(planId: push.planId)],
      );
    });

    test(
      'anschließende werden eine und stehen im gespeicherten Rhythmus',
      () async {
        await repository.saveBreak(pause(0, 6));
        await repository.saveBreak(pause(7, 9));

        expect(await stored(), [pause(0, 9)]);
        expect((await repository.read())!.toJson()['breaks'], [
          {'from': '2026-10-17', 'through': '2026-10-26'},
        ]);
      },
    );

    test('ändern ersetzt die Pause, beenden lässt sie gestern enden', () async {
      await repository.saveBreak(pause(-2, 6));
      await repository.saveBreak(pause(-1, 3), replacing: pause(-2, 6));
      expect(await stored(), [pause(-1, 3)]);

      await repository.endBreak(pause(-1, 3));
      expect(await stored(), [pause(-1, -1)]);
    });

    test('eine heute begonnene Pause entfällt beim Beenden', () async {
      await repository.saveBreak(pause(0, 6));
      await repository.endBreak(pause(0, 6));
      expect(await stored(), isEmpty);
    });

    test('unzulässige und inzwischen geänderte schreiben nichts', () async {
      await repository.saveBreak(pause(0, 6));
      for (final change in [
        () => repository.saveBreak(pause(3, 2)),
        () => repository.saveBreak(pause(0, 366)),
        () => repository.saveBreak(pause(367, 368)),
        () => repository.deleteBreak(pause(0, 5)),
        () => repository.saveBreak(pause(0, 1), replacing: pause(0, 5)),
      ]) {
        await expectLater(change(), throwsA(isA<WorkoutValidationException>()));
      }
      expect(await stored(), [pause(0, 6)]);
    });

    test('Pause und frühere Ziele überstehen einen Moduswechsel und entfallen '
        'mit dem Löschen', () async {
      final slots = [TrainingScheduleSlot(planId: (await plan('A')).planId)];
      Future<TrainingSchedule> save(TrainingScheduleMode mode, {int? goal}) =>
          repository.saveRhythm(mode: mode, slots: slots, weeklyGoal: goal);
      await repository.saveBreak(pause(0, 6));
      await save(TrainingScheduleMode.sequence, goal: 2);
      // Das erste Ziel, in derselben Woche korrigiert.
      await save(TrainingScheduleMode.sequence, goal: 3);
      await save(TrainingScheduleMode.sequence, goal: 2);
      final first = WeeklyGoalPeriod(
        throughWeek: LocalDay(2026, 10, 5),
        goal: null,
      );
      expect((await repository.read())!.continuity.goalHistory, [first]);

      now = now.add(const Duration(days: 14));
      await save(TrainingScheduleMode.sequence, goal: 4);
      now = now.add(const Duration(days: 14));
      final cycle = await save(TrainingScheduleMode.cycle);
      expect(cycle.weeklyGoal, isNull);
      expect(cycle.continuity.breaks, [pause(0, 6)]);
      expect(cycle.continuity.goalHistory, [
        first,
        WeeklyGoalPeriod(throughWeek: LocalDay(2026, 10, 19), goal: 2),
        WeeklyGoalPeriod(throughWeek: LocalDay(2026, 11, 2), goal: 4),
      ]);

      await repository.delete();
      final again = await save(TrainingScheduleMode.cycle);
      expect(again.continuity.breaks, isEmpty);
      expect(again.continuity.goalHistory, isEmpty);
    });
  });

  test('nur Cardio erledigt einen Plan ohne Übungen und rückt die Reihenfolge '
      'weiter (#1186)', () async {
    final cardio = CardioRepository(
      store: store,
      ids: () => _testId(id++),
      clock: () => now,
    );
    training = TrainingLogRepository(
      store: store,
      catalog: _NoCatalog(),
      ids: () => _testId(id++),
      clock: () => now,
      cardio: cardio,
    );
    final endurance = await training.createPlan(
      TrainingPlanModel(
        planId: training.newId(),
        name: 'Ausdauer',
        previousValueSource: PreviousValueSource.exercise,
        cardioBlocks: const [
          PlanCardioBlock(
            cardioBlockId: 'block-1',
            placement: CardioBlockPlacement.before,
            kind: CardioBlockKind.standalone,
            activityType: CardioActivityType.rowing,
            targetMinutes: 20,
          ),
        ],
      ),
    );
    final push = await plan('Push');
    await training.schedule.saveRhythm(
      mode: TrainingScheduleMode.sequence,
      slots: [
        TrainingScheduleSlot(planId: endurance.planId),
        TrainingScheduleSlot(planId: push.planId),
      ],
    );
    Future<String?> next() async =>
        (await training.schedule.readProjection()).nextInSequence();
    Future<void> row(String sessionId, String? blockId) => cardio.saveFinished(
      CardioSession(
        sessionId: sessionId,
        activityType: CardioActivityType.rowing,
        startedAtUtc: now.subtract(const Duration(minutes: 20)),
        endedAtUtc: now,
        heartRateBpm: const [],
        rrIntervalsMs: const [],
        origin: CardioSessionOrigin(cardioBlockId: blockId),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    );

    // Eine freie Einheit derselben Sportart erledigt den Plan nicht.
    await row('11111111-0000-4000-8000-000000000001', null);
    expect(await next(), endurance.planId);

    await row('11111111-0000-4000-8000-000000000002', 'block-1');
    expect(await next(), push.planId);
    final projection = await training.schedule.readProjection();
    expect(projection.hasFinishedOn(projection.today), isFalse);
    expect(projection.lastCompletedOn(projection.today), 'Ausdauer');

    // Noch einmal aus dem Plan: Der Abschluss bleibt bei der ersten Einheit.
    await row('11111111-0000-4000-8000-000000000003', 'block-1');
    expect(
      {
        for (final session in await cardio.readSessions())
          session.sessionId.substring(35): session.completedPlanId,
      },
      {'1': null, '2': endurance.planId, '3': null},
    );
  });
}
