import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/daily_activity_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/health/daily_activity.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000001';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Der App-Sammler liest nur den lokalen Store; es gibt keinen Online-Dienst.
void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late NutritionRepository repository;
  var nextId = 10;
  // Mittags, damit die Zeitzone des Testrechners keinen Tag verschiebt.
  final now = DateTime.utc(2026, 11, 29, 12);

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
    repository = NutritionRepository(store: store, clock: () => now);
  });

  tearDown(() => database.close());

  Future<void> saveCheckIn(int day, int? steps) async {
    await BodyRepository(
      store: store,
      ids: () => _id(nextId++),
      clock: () => now,
    ).saveCheckIn(
      DailyCheckInInput(
        localDate: LocalDay(2026, 11, day).toIso(),
        weightKg: 80,
        steps: steps,
      ),
    );
  }

  Future<void> commit(
    String aggregateType,
    String aggregateId,
    Map<String, Object?> body,
  ) => store.commitMutation(
    MutationDraft(
      mutationId: _id(nextId++),
      aggregateType: aggregateType,
      aggregateId: aggregateId,
      operation: LocalMutationOperation.create,
      baseVersion: 0,
      body: body,
      envelope: localEnvelope(aggregateId: aggregateId, workingCopy: body),
      createdAtUtc: now,
    ),
  );

  Future<void> saveWorkout(int day, int? minutes, {bool deleted = false}) {
    final id = _id(nextId++);
    final started = DateTime.utc(2026, 11, day, 12);
    return commit(
      'workout',
      id,
      Workout(
        workoutId: id,
        title: 'Training',
        startedAtUtc: started,
        endedAtUtc: minutes == null
            ? null
            : started.add(Duration(minutes: minutes)),
        previousValueSource: PreviousValueSource.exercise,
        deletedAtUtc: deleted ? started : null,
      ).toJson(),
    );
  }

  CardioSession cardio(int day, int minutes) {
    final started = DateTime.utc(2026, 11, day, 12);
    return CardioSession(
      sessionId: _id(nextId++),
      startedAtUtc: started,
      endedAtUtc: started.add(Duration(minutes: minutes)),
      heartRateBpm: const [120],
      rrIntervalsMs: const [],
      createdAtUtc: started,
      updatedAtUtc: started,
    );
  }

  test('liest Check-ins, Trainings und Cardio-Einheiten ohne Netz', () async {
    for (var day = 1; day <= 14; day++) {
      await saveCheckIn(day, 8000);
    }
    await saveCheckIn(20, null);
    await saveCheckIn(29, 40000); // heute zählt nicht
    await saveWorkout(10, 60);
    await saveWorkout(12, 60);
    await saveWorkout(13, null); // läuft noch
    await saveWorkout(14, 90, deleted: true);
    final cardioRepository = CardioRepository(
      store: store,
      ids: () => _id(nextId++),
      clock: () => now,
    );
    await cardioRepository.saveFinished(cardio(15, 45));
    final removed = await cardioRepository.saveFinished(cardio(16, 90));
    await cardioRepository.deleteSession(removed.sessionId);

    final suggestion = await repository.readActivitySuggestion();

    expect(suggestion.toJson(), {
      'dailyActivityLevel': 'active',
      'avgSteps': 8000,
      'stepDays': 14,
      'sessions': [
        {
          'kind': EnergyActivityKinds.strength,
          'perWeek': 0.5,
          'minutes': 60,
          'intensity': 'moderate',
        },
        {
          'kind': EnergyActivityKinds.indoorCycling,
          'perWeek': 0.25,
          'minutes': 45,
          'intensity': 'moderate',
        },
      ],
      'notes': <String>[],
    });
  });

  test('reicht die gespeicherte Sportart unverändert durch', () async {
    for (var day = 1; day <= 14; day++) {
      await saveCheckIn(day, 8000);
    }
    // Eine Art, die das Cardio-Modell dieser App noch nicht kennt.
    final walk = cardio(14, 30).toJson()
      ..['activityType'] = EnergyActivityKinds.walking;
    await commit(
      cardioSessionAggregateType,
      walk['sessionId']! as String,
      walk,
    );

    final suggestion = await repository.readActivitySuggestion(
      onDate: LocalDay(2026, 11, 29),
    );

    expect(suggestion.sessions.single.kind, EnergyActivityKinds.walking);
    // 14 · 8.000 − 30 · 110 über 14 Tage.
    expect(suggestion.avgSteps, 7764);
  });

  test('zählt Cardio-Einheiten mit ihrer aktiven Dauer ohne Pausen', () async {
    // 25:00 Uhrzeit mit einer Pause von 2:20 ergeben 22:40 aktive Minuten.
    final paused = cardio(15, 25).copyWith(
      pauses: const [
        CardioPause(startOffsetSeconds: 600, endOffsetSeconds: 740),
      ],
    );
    await commit(cardioSessionAggregateType, paused.sessionId, paused.toJson());

    final suggestion = await repository.readActivitySuggestion();

    expect(suggestion.sessions.single.minutes, 23);
  });

  test(
    'überspringt unlesbare Zeilen statt den Vorschlag abzubrechen',
    () async {
      for (var day = 1; day <= 14; day++) {
        await saveCheckIn(day, 8000);
      }
      await saveWorkout(10, 60);
      // Je eine Zeile ohne Datum, ohne Beginn und ohne Sportart.
      await commit('daily-check-in', _id(nextId++), {'steps': 20000});
      await commit('workout', _id(nextId++), {'title': 'Ohne Beginn'});
      final noKind = cardio(12, 30).toJson()..remove('activityType');
      await commit(
        cardioSessionAggregateType,
        noKind['sessionId']! as String,
        noKind,
      );

      final suggestion = await repository.readActivitySuggestion(
        onDate: LocalDay(2026, 11, 29),
      );

      expect(suggestion.stepDays, 14);
      expect(suggestion.avgSteps, 8000);
      expect(suggestion.sessions.single.kind, EnergyActivityKinds.strength);
    },
  );

  test('nutzt Schritte der Tagesaktivität auch ohne Check-in', () async {
    final days = DailyActivityRepository(
      store: store,
      ids: () => _id(nextId++),
      clock: () => now,
    );
    // Zehn Tage nur aus Apple Health, vier mit Check-in und Health-Wert.
    for (var day = 1; day <= 10; day++) {
      await days.save(
        DailyActivityDay(
          localDate: LocalDay(2026, 11, day).toIso(),
          steps: 6000,
          activeEnergyKcal: 900,
        ),
      );
    }
    for (var day = 11; day <= 14; day++) {
      await saveCheckIn(day, 8000);
      await days.save(
        DailyActivityDay(
          localDate: LocalDay(2026, 11, day).toIso(),
          steps: day.isEven ? 10000 : 7000,
        ),
      );
    }

    final suggestion = await repository.readActivitySuggestion(
      onDate: LocalDay(2026, 11, 29),
    );

    // Je Tag der höhere Wert: 10 × 6000, 2 × 10000, 2 × 8000.
    expect(suggestion.stepDays, 14);
    expect(
      suggestion.avgSteps,
      ((10 * 6000 + 2 * 10000 + 2 * 8000) / 14).round(),
    );
  });

  test('ohne lokale Daten gibt es keine Vorschläge', () async {
    final suggestion = await repository.readActivitySuggestion();

    expect(suggestion.dailyActivityLevel, isNull);
    expect(suggestion.stepDays, 0);
    expect(suggestion.sessions, isEmpty);
    expect(suggestion.notes, ['notEnoughStepDays']);
  });
}
