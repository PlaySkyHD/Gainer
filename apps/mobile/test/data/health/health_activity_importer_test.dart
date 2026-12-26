import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/daily_activity_repository.dart';
import 'package:gainer_mobile/data/repositories/health/daily_recovery_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_activity_importer.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/nutrition/water_intake_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/health_activity_platform.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/health/daily_recovery.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _accountId = '00000000-0000-4000-8000-0000000000a1';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// HKWorkout-UUIDs kommen aus Swift großgeschrieben an und werden klein.
String _hkUuid(int value) =>
    'A0000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late CardioRepository cardio;
  late DailyActivityRepository days;
  late DailyRecoveryRepository recovery;
  late FakeHealthActivityPlatform health;
  late MemoryHealthImportAuthorizationFlag flag;
  late FakeHealthPlatform access;
  late HealthAuthorization authorization;
  late HealthActivityImporter importer;
  var nextId = 100;
  // Mittags, damit die Zeitzone des Testrechners keinen Tag verschiebt.
  var now = DateTime.utc(2026, 11, 29, 12);
  final today = LocalDay.of(now.toLocal()).toIso();
  final yesterday = LocalDay.of(now.toLocal()).addDays(-1).toIso();

  HealthActivityImporter newImporter() => HealthActivityImporter(
    platform: health,
    store: store,
    days: (activity: days, recovery: recovery),
    cardio: cardio,
    authorization: authorization,
    clock: () => now,
  );

  setUp(() {
    nextId = 100;
    now = DateTime.utc(2026, 11, 29, 12);
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
    cardio = CardioRepository(
      store: store,
      ids: () => _id(nextId++),
      clock: () => now,
    );
    days = DailyActivityRepository(
      store: store,
      ids: () => _id(nextId++),
      clock: () => now,
    );
    recovery = DailyRecoveryRepository(
      store: store,
      ids: () => _id(nextId++),
      clock: () => now,
    );
    health = FakeHealthActivityPlatform();
    // Die meisten Fälle gehen von einem Nutzer aus, der den Import schon
    // freigegeben hat; die Gruppe „Berechtigung“ prüft den Weg dorthin.
    flag = MemoryHealthImportAuthorizationFlag()..requested = true;
    access = FakeHealthPlatform();
    authorization = HealthAuthorization(
      platform: access,
      activityImportRequested: flag,
    );
    importer = newImporter();
  });

  tearDown(() async {
    await importer.dispose();
    await database.close();
  });

  Future<List<LocalMutation>> activityOutbox() =>
      store.readOutbox(aggregateType: dailyActivityAggregateType);

  Map<String, dynamic> payloadOf(LocalMutation mutation) =>
      SyncPayloadCodec.serverPayload(
            mutation,
            mutation.body! as Map<String, dynamic>,
            mutation.baseVersion ?? 0,
          )!
          as Map<String, dynamic>;

  HealthWorkout workout(
    int uuid, {
    HealthWorkoutKind kind = HealthWorkoutKind.running,
    bool indoor = false,
    DateTime? start,
    Duration duration = const Duration(minutes: 30),
    String source = 'Apple Watch',
    String bundle = 'com.apple.health.ABC',
    bool fromThisApp = false,
    String? syncIdentifier,
    int heartRatePoints = 0,
    double? distanceKm,
    double? energyKcal,
  }) {
    final begin = start ?? DateTime.utc(2026, 11, 28, 7);
    return HealthWorkout(
      uuid: _hkUuid(uuid).toLowerCase(),
      kind: kind,
      isIndoor: indoor,
      startUtc: begin,
      endUtc: begin.add(duration),
      distanceKm: distanceKm,
      activeEnergyKcal: energyKcal,
      sourceName: source,
      sourceBundleIdentifier: bundle,
      fromThisApp: fromThisApp,
      syncIdentifier: syncIdentifier,
      heartRate: [
        for (var i = 0; i < heartRatePoints; i++)
          HealthHeartRatePoint(offset: Duration(seconds: i * 5), bpm: 140),
      ],
    );
  }

  group('Berechtigung', () {
    test(
      'automatische Läufe fragen nie an und lesen ohne Freigabe nichts',
      () async {
        flag.requested = false;
        final result = await importer.run();
        expect(access.healthAuthorizationRequests, 0);
        expect(result.workoutsRead, isFalse);
        expect(health.dailyRequests, isEmpty);
        expect(health.workoutRequests, isEmpty);
      },
    );

    test('erst die Nutzeraktion fragt an und übernimmt sofort', () async {
      flag.requested = false;
      health.days[today] = (steps: 8400, activeEnergyKcal: 512.5);
      await importer.requestAccessAndRun();
      expect(access.healthAuthorizationRequests, 1);
      expect(flag.requested, isTrue);
      expect(health.dailyRequests, hasLength(1));
      expect(await activityOutbox(), hasLength(1));

      // Danach laufen Start und Rückkehr ohne weitere Anfrage.
      await importer.run();
      await newImporter().run();
      expect(access.healthAuthorizationRequests, 1);
      expect(health.dailyRequests, hasLength(3));
    });

    test('ohne Apple Health wird nichts gelesen', () async {
      flag.requested = false;
      access.available = false;
      final result = await importer.requestAccessAndRun();
      expect(result.workoutsRead, isFalse);
      expect(health.dailyRequests, isEmpty);
      expect(health.workoutRequests, isEmpty);
    });

    test('ein Fehler beim Anfragen gibt nichts frei', () async {
      flag.requested = false;
      access.healthAuthorizationError = StateError('sheet');
      await importer.requestAccessAndRun();
      expect(flag.requested, isFalse);
      await importer.run();
      expect(health.dailyRequests, isEmpty);
      access.healthAuthorizationError = null;
      await importer.requestAccessAndRun();
      expect(access.healthAuthorizationRequests, 2);
      expect(health.dailyRequests, hasLength(1));
    });

    test('eine Freigabe durch eine andere Health-Funktion schaltet den '
        'Import frei', () async {
      flag.requested = false;
      health.days[today] = (steps: 8400, activeEnergyKcal: null);
      // Etwa der Check-in stellt die gemeinsame Anfrage.
      expect(await authorization.request(), isTrue);
      await importer.run();
      expect(access.healthAuthorizationRequests, 1);
      expect(health.dailyRequests, hasLength(1));
      expect(await activityOutbox(), hasLength(1));
    });

    test(
      'ist nichts mehr offen, übernimmt die Nutzeraktion ohne Dialog',
      () async {
        flag.requested = false;
        access.authorizationPending = false;
        await importer.requestAccessAndRun();
        expect(access.healthAuthorizationRequests, 0);
        expect(flag.requested, isTrue);
        expect(health.dailyRequests, hasLength(1));
      },
    );
  });

  group('Tagesaktivität', () {
    test('liest 35 lokale Tage bis jetzt', () async {
      await importer.run();
      final request = health.dailyRequests.single;
      expect(request.toUtc, now);
      final first = LocalDay.of(request.fromUtc.toLocal());
      expect(first.daysUntil(LocalDay.of(now.toLocal())), 34);
      expect(request.fromUtc.toLocal().hour, 0);
    });

    test('speichert einen Tag ohne Check-in samt Sync-Eintrag', () async {
      health.days[today] = (steps: 8432.4, activeEnergyKcal: 512.5);

      final result = await importer.run();

      expect(result.daysSaved, 1);
      final stored = await days.read(today);
      expect(stored!.steps, 8432);
      // Halbe kcal runden von 0 weg.
      expect(stored.activeEnergyKcal, 513);
      final mutation = (await activityOutbox()).single;
      expect(mutation.aggregateId, dailyActivityDayId(_accountId, today));
      expect(
        SyncPayloadCodec.serverOperation(
          mutation,
          mutation.body! as Map<String, dynamic>,
        ),
        'setDailyActivity',
      );
      expect(payloadOf(mutation), {
        'dailyActivityDayId': dailyActivityDayId(_accountId, today),
        'localDate': today,
        'baseVersion': 0,
        'steps': 8432,
        'activeEnergyKcal': 513,
      });
    });

    test('fehlende Werte bleiben null, nie 0', () async {
      health.days[today] = (steps: 1200, activeEnergyKcal: null);
      health.days[yesterday] = (steps: null, activeEnergyKcal: 300);

      await importer.run();

      expect((await days.read(today))!.activeEnergyKcal, isNull);
      expect((await days.read(yesterday))!.steps, isNull);
      final payloads = [for (final m in await activityOutbox()) payloadOf(m)];
      expect(payloads, hasLength(2));
      for (final payload in payloads) {
        expect(payload.containsKey('steps'), isTrue);
        expect(payload.containsKey('activeEnergyKcal'), isTrue);
      }
      expect(
        payloads.firstWhere((p) => p['localDate'] == today)['activeEnergyKcal'],
        isNull,
      );
    });

    test('Tage ohne Daten legen keine Zeile an', () async {
      await importer.run();
      expect(await activityOutbox(), isEmpty);
      expect(await days.readAll(), isEmpty);
    });

    test('unveränderte Tage werden nicht erneut gespeichert', () async {
      health.days[today] = (steps: 4000, activeEnergyKcal: 200);
      await importer.run();
      final second = await importer.run();
      expect(second.daysSaved, 0);
      expect(await activityOutbox(), hasLength(1));
    });

    test('ein späterer Lauf aktualisiert die Teilsumme von heute', () async {
      health.days[today] = (steps: 4000, activeEnergyKcal: 200);
      await importer.run();
      health.days[today] = (steps: 9000, activeEnergyKcal: 450);
      final result = await importer.run();
      expect(result.daysSaved, 1);
      expect((await days.read(today))!.steps, 9000);
      // Ein wartender Stand je Ressource: Der zweite Wert fasst den ersten.
      final pending = await activityOutbox();
      expect(payloadOf(pending.last)['steps'], 9000);
    });

    test('ein leerer Tag löscht keine gespeicherten Werte', () async {
      health.days[today] = (steps: 4000, activeEnergyKcal: 200);
      await importer.run();
      health.days.clear();
      final result = await importer.run();
      expect(result.daysSaved, 0);
      final stored = await days.read(today);
      expect(stored!.steps, 4000);
      expect(stored.activeEnergyKcal, 200);
    });

    test('Werte außerhalb der Grenzen entfallen', () async {
      health.days[today] = (steps: 250000, activeEnergyKcal: 20000.4);
      await importer.run();
      final stored = await days.read(today);
      expect(stored!.steps, isNull);
      expect(stored.activeEnergyKcal, 20000);
    });

    test('die Tages-ID gleicht nie der Wasser-ID', () {
      expect(
        dailyActivityDayId(_accountId, today),
        isNot(waterIntakeDayId(_accountId, today)),
      );
      expect(
        dailyActivityDayId(_accountId, today),
        dailyActivityDayId(_accountId.toUpperCase(), today),
      );
    });
  });

  group('Erholungswerte', () {
    final localToday = LocalDay.of(now.toLocal());

    /// Ortszeit am Tag [back] Tage vor heute.
    DateTime at(int back, int hour, [int minute = 0]) {
      final day = localToday.addDays(-back);
      return DateTime(day.year, day.month, day.day, hour, minute).toUtc();
    }

    HealthNight night({int back = 0, bool fromGainer = false}) => HealthNight(
      localDate: localToday.addDays(-back).toIso(),
      bedtimeUtc: at(back + 1, 23, 10),
      wakeUtc: at(back, 6, 45),
      fromGainer: fromGainer,
    );

    HealthRecoverySample sample(DateTime start, double value) =>
        HealthRecoverySample(startUtc: start, endUtc: start, value: value);

    test(
      'Schlaf, jüngster Ruhepuls und HRV im Schlaf, ohne Check-in',
      () async {
        health.recovery = HealthRecoveryReading(
          nights: [night()],
          restingHeartRates: [sample(at(0, 9), 56), sample(at(0, 7), 59)],
          heartRateVariabilities: [
            sample(at(0, 2), 48),
            sample(at(0, 5), 53),
            sample(at(0, 11), 20),
          ],
        );

        final result = await importer.run();

        expect(result.recoveryDaysSaved, 1);
        expect(
          await recovery.read(today),
          DailyRecoveryDay(
            localDate: today,
            sleepMinutes: 455,
            restingHeartRateBpm: 56,
            // 50,5 rundet auf.
            hrvSdnnMs: 51,
          ),
        );
        expect(await store.readOutbox(), hasLength(1));
      },
    );

    test('nur Schlaf aus Gainer: weder Schlaf noch HRV', () async {
      health.recovery = HealthRecoveryReading(
        nights: [night(fromGainer: true)],
        restingHeartRates: [sample(at(0, 7), 56)],
        heartRateVariabilities: [sample(at(0, 3), 50)],
      );
      await importer.run();
      expect(
        await recovery.read(today),
        DailyRecoveryDay(localDate: today, restingHeartRateBpm: 56),
      );
    });

    test('unverändert oder nicht mehr geliefert speichert nichts', () async {
      var changes = 0;
      importer.recoveryChanges.addListener(() => changes++);
      health.recovery = HealthRecoveryReading(
        nights: [night(back: 1)],
        restingHeartRates: [sample(at(1, 7), 56)],
      );
      await importer.run();
      final stored = await recovery.read(yesterday);
      expect((await importer.run()).recoveryDaysSaved, 0);

      health.recovery = HealthRecoveryReading(
        restingHeartRates: [sample(at(1, 7), 56)],
      );
      expect((await importer.run()).recoveryDaysSaved, 0);
      expect(await recovery.read(yesterday), stored);
      expect(changes, 1);
    });

    test('Werte außerhalb der Grenzen entfallen', () async {
      health.recovery = HealthRecoveryReading(
        nights: [night()],
        restingHeartRates: [sample(at(0, 7), 24.4), sample(at(1, 7), 24.5)],
        heartRateVariabilities: [
          sample(at(0, 3), 0.4),
          sample(at(0, 4), 300),
          sample(at(0, 5), 301),
        ],
      );
      await importer.run();
      final stored = await recovery.read(today);
      expect(stored!.restingHeartRateBpm, isNull);
      expect(stored.hrvSdnnMs, 300);
      expect((await recovery.read(yesterday))!.restingHeartRateBpm, 25);
    });

    test('ein Lesefehler hält die Workouts nicht auf', () async {
      health.recoveryError = StateError('locked');
      health.workouts.add(workout(1, heartRatePoints: 360));
      final result = await importer.run();
      expect(result.recoveryDaysSaved, 0);
      expect(result.imported, 1);
    });

    test('übernimmt sofort nach dem beantworteten Dialog', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      importer.activate();
      await importer.run();
      health.recovery = HealthRecoveryReading(nights: [night()]);

      // Ergänzte Freigaben über eine andere Health-Funktion. Kein eigener Lauf
      // im Test: Er verdeckte einen fehlenden Auslöser.
      final imported = Completer<void>();
      importer.recoveryChanges.addListener(imported.complete);
      expect(await authorization.request(), isTrue);
      await imported.future.timeout(const Duration(seconds: 5));
      expect((await recovery.read(today))!.sleepMinutes, 455);

      // Ohne offene Typen gibt es keinen Dialog und keinen weiteren Lauf. Der
      // erste muss dafür fertig sein, sonst schlösse sich ein weiterer ihm an.
      await importer.run();
      final reads = health.dailyRequests.length;
      expect(await authorization.request(), isTrue);
      await pumpEventQueue();
      expect(health.dailyRequests, hasLength(reads));
    });
  });

  group('Workouts', () {
    test('legt eine Einheit mit Herkunft und UUID als ID an', () async {
      health.workouts.add(
        workout(1, heartRatePoints: 360, distanceKm: 5.234, energyKcal: 310.6),
      );

      final result = await importer.run();

      expect(result.imported, 1);
      final id = _hkUuid(1).toLowerCase();
      final session = await cardio.readSession(id);
      expect(session, isNotNull);
      expect(session!.activityType, CardioActivityType.running);
      expect(session.source, CardioSessionSource.healthKit);
      expect(session.sourceName, 'Apple Watch');
      expect(session.targetZone, isNull);
      expect(session.rrIntervalsMs, isEmpty);
      expect(session.distanceKm, 5.23);
      expect(session.energyKcal, 311);
      expect(session.energyMethod, UnitEnergyMethod.imported);
      expect(session.sampleIntervalSeconds, 5);
      expect(session.heartRateBpm, hasLength(30 * 60 ~/ 5 + 1));
      final mutation = (await store.readOutbox(
        aggregateType: cardioSessionAggregateType,
      )).single;
      expect(
        SyncPayloadCodec.serverOperation(
          mutation,
          mutation.body! as Map<String, dynamic>,
        ),
        'saveCardioSession',
      );
      final body = (payloadOf(mutation)['session'] as Map)
          .cast<String, Object?>();
      expect(body['sessionId'], id);
      expect(body['source'], 'healthKit');
      expect(body['sourceName'], 'Apple Watch');
      expect(body.containsKey('targetZone'), isFalse);
      expect(
        await store.readSyncMetadata(HealthActivityImporter.anchorKey),
        isNotNull,
      );
    });

    test('ordnet Sportarten zu und zählt übersprungene Arten', () async {
      var start = DateTime.utc(2026, 11, 1, 6);
      HealthWorkout next(
        int uuid,
        HealthWorkoutKind kind, {
        bool indoor = false,
      }) {
        start = start.add(const Duration(hours: 2));
        return workout(uuid, kind: kind, indoor: indoor, start: start);
      }

      health.workouts.addAll([
        next(1, HealthWorkoutKind.running),
        next(2, HealthWorkoutKind.walking),
        next(3, HealthWorkoutKind.cycling, indoor: true),
        next(4, HealthWorkoutKind.rowing),
        next(5, HealthWorkoutKind.elliptical),
        next(6, HealthWorkoutKind.stairClimbing),
        next(7, HealthWorkoutKind.crossCountrySkiing, indoor: true),
        next(8, HealthWorkoutKind.cycling),
        next(9, HealthWorkoutKind.crossCountrySkiing),
        next(10, HealthWorkoutKind.other),
        next(11, HealthWorkoutKind.hiking),
        next(12, HealthWorkoutKind.running, indoor: true),
        next(13, HealthWorkoutKind.walking, indoor: true),
        next(14, HealthWorkoutKind.hiking, indoor: true),
      ]);

      final result = await importer.run();

      expect(result.imported, 12);
      expect(result.skippedByType, 2);
      final types = {
        for (final session in await cardio.readSessions())
          session.sessionId: session.activityType,
      };
      expect(types, {
        _hkUuid(1).toLowerCase(): CardioActivityType.running,
        _hkUuid(2).toLowerCase(): CardioActivityType.walking,
        _hkUuid(3).toLowerCase(): CardioActivityType.indoorCycling,
        _hkUuid(4).toLowerCase(): CardioActivityType.rowing,
        _hkUuid(5).toLowerCase(): CardioActivityType.elliptical,
        _hkUuid(6).toLowerCase(): CardioActivityType.stairStepper,
        _hkUuid(7).toLowerCase(): CardioActivityType.skiErgometer,
        _hkUuid(8).toLowerCase(): CardioActivityType.outdoorCycling,
        _hkUuid(11).toLowerCase(): CardioActivityType.hiking,
        _hkUuid(12).toLowerCase(): CardioActivityType.treadmill,
        _hkUuid(13).toLowerCase(): CardioActivityType.treadmill,
        _hkUuid(14).toLowerCase(): CardioActivityType.hiking,
      });
    });

    test('ein schon importierter Indoor-Lauf bleibt Laufen', () async {
      // Vor dem Laufband als „Laufen“ übernommen (#937).
      health.workouts.add(workout(1));
      await importer.run();
      health.workouts
        ..clear()
        ..add(workout(1, indoor: true));
      await store.deleteSyncMetadata(HealthActivityImporter.anchorKey);

      final result = await importer.run();

      expect(result.imported, 0);
      expect(result.skippedKnown, 1);
      final session = (await cardio.readSessions()).single;
      expect(session.activityType, CardioActivityType.running);
    });

    test('überspringt Workouts, die Gainer selbst geschrieben hat', () async {
      health.workouts.addAll([
        workout(1, fromThisApp: true),
        workout(
          2,
          start: DateTime.utc(2026, 11, 27, 7),
          bundle: 'com.example.other',
          syncIdentifier: 'gainer.cardio.v1.abc',
        ),
        workout(
          3,
          start: DateTime.utc(2026, 11, 26, 7),
          syncIdentifier: 'gainer.health.workout.v1.def',
        ),
      ]);

      final result = await importer.run();

      expect(result.skippedOwn, 3);
      expect(result.imported, 0);
      expect(await cardio.readSessions(), isEmpty);
    });

    test('ein erneuter Import ist idempotent', () async {
      health.workouts.add(workout(1));
      await importer.run();
      // Neuer Anker, z. B. nach zurückgesetzten Daten: dieselben Workouts.
      await store.deleteSyncMetadata(HealthActivityImporter.anchorKey);

      final result = await importer.run();

      expect(result.imported, 0);
      expect(result.skippedKnown, 1);
      expect(
        await store.readOutbox(aggregateType: cardioSessionAggregateType),
        hasLength(1),
      );
    });

    test('der Anker liefert beim nächsten Lauf nur neue Workouts', () async {
      health.workouts.add(workout(1));
      await importer.run();
      health.workouts.add(workout(2, start: DateTime.utc(2026, 11, 29, 6)));

      final result = await importer.run();

      expect(result.imported, 1);
      expect(health.workoutRequests.last.anchor, isNotNull);
      expect(await cardio.readSessions(), hasLength(2));
    });

    test('eine gelöschte Einheit kommt nicht zurück', () async {
      health.workouts.add(workout(1));
      await importer.run();
      final id = _hkUuid(1).toLowerCase();
      await cardio.deleteSession(id);
      await store.deleteSyncMetadata(HealthActivityImporter.anchorKey);

      var result = await importer.run();
      expect(result.skippedKnown, 1);
      expect(await cardio.readSessions(), isEmpty);

      // Nach der bestätigten Löschung fehlt die lokale Zeile; der Merker hält.
      await (database.delete(
        database.localResources,
      )..where((t) => t.aggregateId.equals(id))).go();
      await store.deleteSyncMetadata(HealthActivityImporter.anchorKey);
      result = await importer.run();
      expect(result.skippedKnown, 1);
      expect(await cardio.readSessions(), isEmpty);
    });

    test('eine Löschmarke des Servers verhindert den Import', () async {
      final id = _hkUuid(1).toLowerCase();
      await database
          .into(database.localTombstones)
          .insert(
            LocalTombstonesCompanion.insert(
              resourceType: 'CardioSession',
              resourceId: id,
              revision: 7,
            ),
          );
      health.workouts.add(workout(1));

      final result = await importer.run();

      expect(result.skippedKnown, 1);
      expect(await cardio.hasSession(id), isFalse);
    });

    test(
      'überspringt Workouts, die eine vorhandene Einheit überlappen',
      () async {
        final recorded = cardio.newSessionId();
        await cardio.saveFinished(
          CardioSession(
            sessionId: recorded,
            activityType: CardioActivityType.running,
            startedAtUtc: DateTime.utc(2026, 11, 28, 7),
            endedAtUtc: DateTime.utc(2026, 11, 28, 7, 30),
            heartRateBpm: const [],
            rrIntervalsMs: const [],
            createdAtUtc: now,
            updatedAtUtc: now,
          ),
        );
        health.workouts.addAll([
          // Von Strava zurückgeschrieben, leicht verschoben.
          workout(
            1,
            start: DateTime.utc(2026, 11, 28, 7, 1),
            bundle: 'com.strava.stravaride',
            source: 'Strava',
          ),
          // Überlappt nur 10 von 30 Minuten: eigene Einheit.
          workout(2, start: DateTime.utc(2026, 11, 28, 7, 20)),
        ]);

        final result = await importer.run();

        expect(result.skippedOverlap, 1);
        expect(result.imported, 1);
        expect(await cardio.hasSession(_hkUuid(2).toLowerCase()), isTrue);
      },
    );

    test(
      'überspringt ein Workout, das ein Assistent nachgetragen hat',
      () async {
        final logged = cardio.newSessionId();
        await cardio.saveFinished(
          CardioSession(
            sessionId: logged,
            activityType: CardioActivityType.running,
            startedAtUtc: DateTime.utc(2026, 11, 28, 7),
            endedAtUtc: DateTime.utc(2026, 11, 28, 7, 30),
            heartRateBpm: const [],
            rrIntervalsMs: const [],
            averageHeartRateBpm: 140,
            origin: const CardioSessionOrigin(
              source: CardioSessionSource.manual,
              sourceName: 'Claude',
            ),
            createdAtUtc: now,
            updatedAtUtc: now,
          ),
        );
        // Die Uhr liefert dieselbe Einheit eine Minute später.
        health.workouts.add(
          workout(1, start: DateTime.utc(2026, 11, 28, 7, 1)),
        );

        final result = await importer.run();

        expect(result.skippedOverlap, 1);
        expect(result.imported, 0);
        expect(await cardio.hasSession(_hkUuid(1).toLowerCase()), isFalse);
      },
    );

    test('eine laufende Aufzeichnung geht vor', () async {
      await cardio.writeDraft(
        CardioDraft(
          sessionId: cardio.newSessionId(),
          startedAtUtc: now.subtract(const Duration(minutes: 20)),
          warmupSeconds: 0,
        ),
      );
      health.workouts.add(
        workout(
          1,
          start: now.subtract(const Duration(minutes: 19)),
          duration: const Duration(minutes: 18),
        ),
      );

      final result = await importer.run();

      expect(result.skippedOverlap, 1);
      expect(await cardio.readSessions(), isEmpty);
    });

    test('behält im Stapel die Quelle außer Strava', () async {
      health.workouts.addAll([
        workout(
          1,
          bundle: 'com.strava.stravaride',
          source: 'Strava',
          heartRatePoints: 400,
        ),
        workout(2, heartRatePoints: 300),
      ]);

      final result = await importer.run();

      expect(result.imported, 1);
      expect(result.skippedOverlap, 1);
      final kept = (await cardio.readSessions()).single;
      expect(kept.sessionId, _hkUuid(2).toLowerCase());
      expect(kept.sourceName, 'Apple Watch');
    });

    test('bei gleicher Quelle zählen Pulswerte, dann Dauer', () async {
      health.workouts.addAll([
        workout(1, bundle: 'com.a', heartRatePoints: 100),
        workout(2, bundle: 'com.b', heartRatePoints: 200),
        workout(
          3,
          start: DateTime.utc(2026, 11, 27, 7),
          bundle: 'com.a',
          duration: const Duration(minutes: 20),
        ),
        workout(
          4,
          start: DateTime.utc(2026, 11, 27, 7),
          bundle: 'com.b',
          duration: const Duration(minutes: 25),
        ),
      ]);

      await importer.run();

      final ids = {
        for (final session in await cardio.readSessions()) session.sessionId,
      };
      expect(ids, {_hkUuid(2).toLowerCase(), _hkUuid(4).toLowerCase()});
    });

    test('überspringt Einheiten, die der Server ablehnen würde', () async {
      health.workouts.addAll([
        workout(1, duration: const Duration(hours: 25)),
        workout(
          2,
          start: DateTime.utc(2026, 11, 27, 7),
          duration: Duration.zero,
        ),
      ]);

      final result = await importer.run();

      expect(result.skippedInvalid, 2);
      expect(await cardio.readSessions(), isEmpty);
    });

    test('die Pulsreihe übersteht App- und Servergrenzen', () async {
      // 61,7 s mit unregelmäßigen Pulswerten außerhalb und innerhalb der
      // Grenzen.
      health.workouts.add(
        HealthWorkout(
          uuid: _hkUuid(1).toLowerCase(),
          kind: HealthWorkoutKind.running,
          isIndoor: false,
          startUtc: DateTime.utc(2026, 11, 28, 7),
          endUtc: DateTime.utc(2026, 11, 28, 7, 1, 1, 700),
          sourceName: 'Apple Watch',
          sourceBundleIdentifier: 'com.apple.health',
          heartRate: [
            for (var ms = 0; ms <= 61700; ms += 900)
              HealthHeartRatePoint(
                offset: Duration(milliseconds: ms),
                bpm: ms < 3000 ? 300 : 95 + ms / 1000,
              ),
          ],
        ),
      );

      await importer.run();

      final session = (await cardio.readSessions()).single;
      final seconds =
          session.endedAtUtc.difference(session.startedAtUtc).inMicroseconds /
          Duration.microsecondsPerSecond;
      final serverMax = (seconds / session.sampleIntervalSeconds).ceil() + 1;
      expect(session.heartRateBpm.length, lessThanOrEqualTo(serverMax));
      expect(session.heartRateBpm.length, 13);
      expect(
        session.heartRateBpm.every(
          (bpm) => bpm == 0 || (bpm >= 25 && bpm <= 250),
        ),
        isTrue,
      );
      // `sanitize` hätte sonst gekürzt: Die gespeicherte Reihe ist vollständig.
      expect(
        CardioRepository.sanitize(session).heartRateBpm,
        session.heartRateBpm,
      );
    });

    test('speichert den Anker erst nach dem gespeicherten Stapel', () async {
      health.workouts.add(workout(1));
      await store.freezeWritesIfOutboxEmpty();

      var result = await importer.run();

      expect(result.imported, 0);
      expect(result.workoutsRead, isFalse);
      expect(
        await store.readSyncMetadata(HealthActivityImporter.anchorKey),
        isNull,
      );

      await store.unfreezeWrites();
      result = await importer.run();
      expect(result.imported, 1);
      expect(health.workoutRequests.last.anchor, isNull);
      expect(
        await store.readSyncMetadata(HealthActivityImporter.anchorKey),
        isNotNull,
      );
    });

    test('der erste Lauf liest Workouts der letzten 35 Tage', () async {
      await importer.run();
      expect(
        health.workoutRequests.single.sinceUtc,
        now.subtract(const Duration(days: 35)),
      );
    });
  });

  group('Ablauf', () {
    test('ein zweiter Auslöser schließt sich dem laufenden Lauf an', () async {
      health.workoutGate = Completer<void>();
      health.workouts.add(workout(1));

      final first = importer.run();
      final second = importer.run();
      await pumpEventQueue();
      health.workoutGate!.complete();
      final results = await Future.wait([first, second]);

      expect(identical(results.first, results.last), isTrue);
      expect(health.workoutRequests, hasLength(1));
      expect(results.first.imported, 1);
    });

    test('läuft beim Aktivieren und bei jeder Rückkehr in die App', () async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      importer.activate();
      await pumpEventQueue();
      expect(health.workoutRequests, hasLength(1));

      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await pumpEventQueue();
      expect(health.workoutRequests, hasLength(1));

      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(health.workoutRequests, hasLength(2));
      // Der Anker des ersten Laufs gilt beim zweiten.
      expect(health.workoutRequests.last.anchor, isNotNull);
    });

    test('ein inaktives Konto importiert nichts', () async {
      importer = HealthActivityImporter(
        platform: health,
        store: store,
        days: (activity: days, recovery: recovery),
        cardio: cardio,
        authorization: authorization,
        clock: () => now,
        isActive: () => false,
      );
      health.days[today] = (steps: 100, activeEnergyKcal: null);
      await importer.run();
      expect(access.healthAuthorizationRequests, 0);
      expect(await activityOutbox(), isEmpty);
    });

    test('ein Lesefehler der Tage hält die Workouts nicht auf', () async {
      health.dailyError = StateError('locked');
      health.workouts.add(workout(1));
      final result = await importer.run();
      expect(result.imported, 1);
    });
  });
}
