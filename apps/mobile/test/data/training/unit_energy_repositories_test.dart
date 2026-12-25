import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/repositories/training/unit_energy_people.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../../support/personal_data_support.dart';
import '../../support/unit_energy_support.dart';

const _account = '00000000-0000-4000-8000-000000000001';
String _testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

const _man = UnitEnergyPerson(
  weightKg: 80,
  sex: ProfileSex.male,
  ageYears: 35,
  heightCm: 180,
);

/// Feste Körperwerte; merkt sich die abgefragten Startzeiten.
class _People implements UnitEnergyPersonSource {
  _People(this.person);

  UnitEnergyPerson person;
  final asked = <DateTime>[];

  @override
  Future<UnitEnergyPerson> personAt(DateTime startedAtUtc) async {
    asked.add(startedAtUtc);
    return person;
  }
}

class _NoCatalog implements ExerciseCatalogProvider {
  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() async =>
      const BaseCatalog(exercises: []);
}

final _start = DateTime.utc(2026, 12, 9, 17);

CardioSession _session(
  String id, {
  CardioActivityType type = CardioActivityType.indoorCycling,
  double? powerWatts,
  double? energyKcal,
  UnitEnergyMethod? method,
  String? source,
}) => CardioSession(
  sessionId: id,
  activityType: type,
  startedAtUtc: _start,
  endedAtUtc: _start.add(const Duration(minutes: 30)),
  heartRateBpm: const [],
  rrIntervalsMs: const [],
  averagePowerWatts: powerWatts,
  energyKcal: energyKcal,
  energyMethod: method,
  origin: CardioSessionOrigin(source: source),
  createdAtUtc: _start,
  updatedAtUtc: _start,
);

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  var nextId = 100;
  var now = DateTime.utc(2026, 12, 9, 18);

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _account);
    nextId = 100;
    now = DateTime.utc(2026, 12, 9, 18);
  });

  tearDown(() => database.close());

  test('UnitEnergyPeople liest Profil, Alter am Tag und das Gewicht am oder '
      'vor dem lokalen Starttag', () async {
    final personalData = personalDataFor(store, now: now);
    final body = BodyRepository(store: store);
    await saveProfileValues(
      personalData,
      const UserProfile(
        birthDate: '1991-12-10',
        heightCm: 180,
        sex: ProfileSex.male,
      ),
    );
    await body.saveCheckIn(
      const DailyCheckInInput(localDate: '2026-12-01', weightKg: 80),
    );
    await body.saveCheckIn(
      const DailyCheckInInput(localDate: '2026-12-10', weightKg: 90),
    );
    final people = UnitEnergyPeople(
      personalData: personalData,
      body: body,
      localDayOf: (instant) =>
          instant.toUtc().toIso8601String().substring(0, 10),
    );

    final person = await people.personAt(_start);

    expect(person.weightKg, 80);
    expect(person.sex, ProfileSex.male);
    expect(person.heightCm, 180);
    // Am 9.12.2026 noch 34, erst am 10.12. 35.
    expect(person.ageYears, 34);
    expect(
      (await people.personAt(DateTime.utc(2026, 12, 10, 12))).weightKg,
      90,
    );
    personalData.dispose();
  });

  group('Cardio', () {
    late _People people;
    late CardioRepository repository;

    setUp(() {
      people = _People(_man);
      repository = CardioRepository(
        store: store,
        ids: () => _testId(nextId++),
        clock: () => now,
        energyPeople: people,
      );
    });

    test('saveFinished schätzt die Energie aus der Leistung', () async {
      final saved = await repository.saveFinished(
        _session(_testId(1), powerWatts: 150),
      );

      expect(
        saved.energy,
        const UnitEnergyValue(
          energyKcal: 295,
          method: UnitEnergyMethod.power,
          algorithm: UnitEnergy.algorithmVersion,
        ),
      );
      expect(people.asked, [_start]);
      expect((await repository.readSession(_testId(1)))!.energy, saved.energy);
    });

    test('importierte Energie bleibt, ohne Gewicht gibt es keine', () async {
      final imported = await repository.saveFinished(
        _session(
          _testId(2),
          type: CardioActivityType.running,
          energyKcal: 412,
          method: UnitEnergyMethod.imported,
          source: CardioSessionSource.healthKit,
        ),
      );
      expect(
        imported.energy,
        const UnitEnergyValue(
          energyKcal: 412,
          method: UnitEnergyMethod.imported,
        ),
      );

      people.person = const UnitEnergyPerson(sex: ProfileSex.male);
      final without = await repository.saveFinished(
        _session(_testId(3), type: CardioActivityType.rowing),
      );
      expect(without.energy, UnitEnergyValue.none);
    });

    test('von Hand eintragen, leeren und Distanz nachtragen', () async {
      final id = _testId(4);
      final saved = await repository.saveFinished(
        _session(id, type: CardioActivityType.running),
      );
      expect(saved.energyKcal, 335);
      expect(saved.energyMethod, UnitEnergyMethod.met);

      // Unverändertes Feld: die Schätzung rechnet mit der Distanz neu.
      final withDistance = await repository.updateDetails(
        id,
        distanceKm: 5,
        energyKcal: saved.energyKcal,
      );
      expect(withDistance.energyKcal, 405);
      expect(withDistance.energyMethod, UnitEnergyMethod.speed);

      final manual = await repository.updateDetails(
        id,
        distanceKm: 5,
        energyKcal: 300,
      );
      expect(
        manual.energy,
        const UnitEnergyValue(energyKcal: 300, method: UnitEnergyMethod.manual),
      );

      // Von Hand bleibt, wenn sich die Distanz ändert.
      final kept = await repository.updateDetails(
        id,
        distanceKm: 6,
        energyKcal: 300,
      );
      expect(kept.energyMethod, UnitEnergyMethod.manual);

      // Leeren stellt die Schätzung wieder her.
      final cleared = await repository.updateDetails(id, distanceKm: 5);
      expect(cleared.energyKcal, 405);
      expect(cleared.energyMethod, UnitEnergyMethod.speed);
    });
  });

  group('Krafttraining', () {
    late _People people;
    late TrainingLogRepository repository;

    setUp(() {
      people = _People(_man);
      repository = TrainingLogRepository(
        store: store,
        catalog: _NoCatalog(),
        ids: () => _testId(nextId++),
        clock: () => now,
        energyPeople: people,
      );
    });

    test('Beenden schätzt mit MET, Fortsetzen nimmt die Schätzung weg, '
        'Uhr-Energie bleibt', () async {
      now = DateTime.utc(2026, 12, 9, 17);
      final started = await repository.startEmpty();
      expect(people.asked, isEmpty);

      now = DateTime.utc(2026, 12, 9, 17, 58);
      final finished = await repository.finishWorkout(started.workoutId);
      expect(
        finished.energy,
        const UnitEnergyValue(
          energyKcal: 200,
          method: UnitEnergyMethod.met,
          algorithm: UnitEnergy.algorithmVersion,
        ),
      );
      expect(
        (await repository.readWorkout(started.workoutId))!.energy,
        finished.energy,
      );

      // Start 10 Minuten später: die Schätzung rechnet mit 48 Minuten neu.
      final shifted = await repository.saveWorkout(
        finished.copyWith(startedAtUtc: DateTime.utc(2026, 12, 9, 17, 10)),
      );
      expect(shifted.energy.energyKcal, 166);

      // Ein unvollständiges Profil rechnet mit 1 kcal je kg und Stunde.
      people.person = const UnitEnergyPerson(weightKg: 80);
      final renamed = await repository.saveWorkout(
        finished.copyWith(title: 'Push'),
      );
      expect(renamed.energyKcal, 193);

      final resumed = await repository.resumeWorkout(started.workoutId);
      expect(resumed.energy, UnitEnergyValue.none);

      const watch = UnitEnergyValue(
        energyKcal: 321,
        method: UnitEnergyMethod.watch,
      );
      final measured = await repository.saveWorkout(
        resumed.copyWith(
          endedAtUtc: () => DateTime.utc(2026, 12, 9, 18, 10),
          energy: watch,
        ),
      );
      expect(measured.energy, watch);
    });
  });

  test('die Schätzung lässt Cardio im Training weg, auch die laufende Einheit '
      '(#1186)', () async {
    final cardio = CardioRepository(
      store: store,
      ids: () => _testId(nextId++),
      clock: () => now,
    );
    final training = TrainingLogRepository(
      store: store,
      catalog: _NoCatalog(),
      ids: () => _testId(nextId++),
      clock: () => now,
      cardio: cardio,
      energyPeople: FixedEnergyPeople.man(),
    );
    now = _start;
    final workout = await training.startEmpty();
    now = _start.add(const Duration(minutes: 90));
    // 17:00 bis 17:30 gespeichert, ab 18:00 läuft noch eine Einheit.
    await cardio.saveFinished(_session('11111111-0000-4000-8000-000000000001'));
    await cardio.writeDraft(
      CardioDraft(
        sessionId: '11111111-0000-4000-8000-000000000002',
        startedAtUtc: _start.add(const Duration(minutes: 60)),
        targetZone: null,
        warmupSeconds: 0,
      ),
    );

    final finished = await training.finishWorkout(workout.workoutId);

    // 90 min ohne 60 min Cardio: 30 min Krafttraining.
    expect(finished.energy.method, UnitEnergyMethod.met);
    expect(
      finished.energy.energyKcal,
      UnitEnergy.resolve(
        kind: UnitEnergy.strengthKind,
        activeSeconds: 1800,
        person: FixedEnergyPeople.man().person,
      ).energyKcal,
    );
  });
}

extension on Workout {
  double? get energyKcal => energy.energyKcal;
}
