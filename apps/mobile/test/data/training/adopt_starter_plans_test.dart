import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/repositories/training/training_schedule_repository.dart';
import 'package:gainer_mobile/domain/models/training/starter_plans.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../support/starter_catalog.dart';
import '../../ui/training/training_plans_test_support.dart';
import '../../ui/training/training_test_support.dart';

void main() {
  late TrainingHarness harness;
  late StarterCatalog catalog;

  setUp(() async {
    catalog = StarterCatalog();
    harness = await TrainingHarness.create(catalog: catalog);
  });
  tearDown(() => harness.dispose());

  Future<List<String>> planNames() async => [
    for (final plan in await harness.repository.readPlans()) plan.name,
  ];

  /// Lässt den [n]-ten Outbox-Eintrag dieser Art scheitern.
  Future<void> failInsert(String aggregateType, {required int n}) =>
      harness.database.customStatement('''
        CREATE TRIGGER fail_insert BEFORE INSERT ON local_outbox
        WHEN NEW.aggregate_type = '$aggregateType' AND
          (SELECT COUNT(*) FROM local_outbox
            WHERE aggregate_type = '$aggregateType') = ${n - 1}
        BEGIN SELECT RAISE(ABORT, 'kaputt'); END''');

  for (final program in StarterProgram.values) {
    test('${program.name}: Pläne in Reihenfolge, der erste ist dran', () async {
      await harness.repository.adoptStarterPlans(program);

      final plans = await harness.repository.readPlans();
      expect(plans.map((plan) => plan.name), program.plans.map((p) => p.name));
      for (final (index, plan) in plans.indexed) {
        final expected = program.plans[index].exercises;
        expect(
          [for (final e in plan.entries) (e.exerciseId, e.workingSets)],
          [for (final e in expected) (e.exercise.id, e.sets)],
        );
        expect(plan.entries.map((e) => e.notes), [
          for (final e in expected) e.range.notes,
        ]);
      }
      final rhythm = await harness.repository.schedule.read();
      expect(rhythm!.mode, TrainingScheduleMode.sequence);
      expect(
        rhythm.slots.map((slot) => slot.planId),
        plans.map((plan) => plan.planId),
      );
      final projection = await harness.repository.readScheduleProjection();
      expect(projection.schedule, isNotNull);
    });
  }

  test('sendet die Pläne vor dem Rhythmus', () async {
    await harness.repository.adoptStarterPlans(StarterProgram.upperLower);

    final outbox = await harness.store.readOutbox();
    expect(outbox.map((entry) => entry.aggregateType), [
      for (var i = 0; i < 4; i++) 'training-plan',
      trainingScheduleAggregateType,
    ]);
  });

  for (final (type, n) in [
    ('training-plan', 2),
    (trainingScheduleAggregateType, 1),
  ]) {
    test('scheitert $type Nr. $n, bleibt nichts gespeichert', () async {
      final reported = <LocalMutation>[];
      final subscription = harness.store.committedMutations.listen(
        reported.add,
      );
      addTearDown(subscription.cancel);
      await failInsert(type, n: n);

      await expectLater(
        harness.repository.adoptStarterPlans(StarterProgram.fullBody),
        throwsA(anything),
      );

      expect(await planNames(), isEmpty);
      expect(await harness.repository.schedule.read(), isNull);
      expect(await harness.store.readOutbox(), isEmpty);
      expect(reported, isEmpty);

      // Ein neuer Versuch gelingt danach vollständig.
      await harness.database.customStatement('DROP TRIGGER fail_insert');
      await harness.repository.adoptStarterPlans(StarterProgram.fullBody);
      expect(await planNames(), ['Ganzkörper A', 'Ganzkörper B']);
    });
  }

  test('lässt vorhandene Pläne und den Rhythmus unverändert', () async {
    final own = await seedPlan(harness, name: 'Ganzkörper A');
    await harness.repository.schedule.saveRhythm(
      mode: TrainingScheduleMode.sequence,
      slots: [TrainingScheduleSlot(planId: own.planId)],
    );
    final before = (await harness.repository.schedule.read())!.toJson();

    await harness.repository.adoptStarterPlans(StarterProgram.fullBody);

    final plans = await harness.repository.readPlans();
    expect(plans.first.toJson(), own.toJson());
    expect(await planNames(), ['Ganzkörper A', 'Ganzkörper A', 'Ganzkörper B']);
    expect((await harness.repository.schedule.read())!.toJson(), before);
  });

  test('nach einem gelöschten Rhythmus gilt wieder einer', () async {
    final own = await seedPlan(harness, name: 'Eigener');
    await harness.repository.schedule.saveRhythm(
      mode: TrainingScheduleMode.sequence,
      slots: [TrainingScheduleSlot(planId: own.planId)],
    );
    final id = (await harness.repository.schedule.read())!.scheduleId;
    await harness.markOutboxSent();
    await harness.repository.schedule.delete();

    await harness.repository.adoptStarterPlans(StarterProgram.fullBody);

    final rhythm = await harness.repository.schedule.read();
    expect(rhythm!.scheduleId, id);
    expect(rhythm.slots, hasLength(2));
  });

  test(
    'ohne geladenen Katalog oder mit fehlender Übung entsteht nichts',
    () async {
      catalog.cached = false;
      await expectLater(
        harness.repository.adoptStarterPlans(StarterProgram.fullBody),
        throwsA(isA<StarterCatalogMissingException>()),
      );
      final partial = await TrainingHarness.create(
        catalog: StarterCatalog(missing: {StarterExercise.calfRaise}),
      );
      addTearDown(partial.dispose);
      await expectLater(
        partial.repository.adoptStarterPlans(StarterProgram.fullBody),
        throwsA(isA<StarterCatalogMissingException>()),
      );
      expect(await planNames(), isEmpty);
      expect(await partial.repository.readPlans(), isEmpty);
    },
  );

  test('zwei gleichzeitige Aufrufe legen die Pläne einmal an', () async {
    await Future.wait([
      harness.repository.adoptStarterPlans(StarterProgram.fullBody),
      harness.repository.adoptStarterPlans(StarterProgram.fullBody),
    ]);
    expect(await planNames(), hasLength(2));
  });
}
