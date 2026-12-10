import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/training/workout_heart_rate_drafts.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate_draft.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_heart_rate_recorder.dart';

import 'training_test_support.dart';

/// Native Überwachung wie auf dem iPhone: Der Puffer gilt je Überwachung,
/// beginnt bei Sequenz 1 und nimmt nur bei laufender Überwachung Werte auf.
class _Monitor implements HeartRatePlatform {
  String? sessionId;
  String? sensorId = 'sensor-1';
  final started = <HeartRateMonitoringConfig>[];
  final stopped = <String>[];
  final _buffer = <CardioSample>[];
  var _sequence = 0;

  void emit(DateTime atUtc, int bpm) {
    if (sessionId == null) return;
    _buffer.add(CardioSample(sequence: ++_sequence, atUtc: atUtc, bpm: bpm));
  }

  /// So viele Statusabfragen scheitern als Nächstes.
  int failingReads = 0;

  /// Hält Statusabfragen an, bis der Test ihn abschließt.
  Completer<void>? readGate;

  @override
  Future<HeartRateStatus> readStatus(int afterSequence) async {
    await readGate?.future;
    if (failingReads > 0) {
      failingReads--;
      throw StateError('Bluetooth nicht bereit');
    }
    return _status(afterSequence);
  }

  HeartRateStatus _status(int afterSequence) => HeartRateStatus(
    connectionState: HeartRateConnectionState.connected,
    sensorId: sensorId,
    sensorName: sensorId == null ? null : 'Polar H10',
    monitoringSessionId: sessionId,
    lastSequence: _sequence,
    samples: [
      for (final sample in _buffer)
        if (sample.sequence > afterSequence) sample,
    ],
  );

  /// Hält den Start auf, bis der Test ihn freigibt.
  Completer<void>? startGate;

  @override
  Future<void> startMonitoring(HeartRateMonitoringConfig config) async {
    started.add(config);
    await startGate?.future;
    sessionId = config.sessionId;
    _buffer.clear();
    _sequence = 0;
  }

  @override
  Future<void> stopMonitoring(String sessionId) async {
    stopped.add(sessionId);
    if (this.sessionId != sessionId) return;
    this.sessionId = null;
    _buffer.clear();
    _sequence = 0;
  }

  @override
  Future<void> updateMonitoring(HeartRateMonitoringConfig config) async {}

  @override
  Future<List<HeartRateSensor>> scan(Duration duration) async => const [];

  @override
  Future<bool> connect(String sensorId) async => true;

  @override
  Future<void> disconnect() async {}
}

class _FailingDrafts extends WorkoutHeartRateDrafts {
  _FailingDrafts(super.store);

  int failingWrites = 0;

  @override
  Future<void> write(WorkoutHeartRateDraft draft) async {
    if (failingWrites > 0) {
      failingWrites--;
      throw StateError('Speicher voll');
    }
    await super.write(draft);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final start = DateTime.utc(2026, 12, 10, 18);
  DateTime at(int seconds) => start.add(Duration(seconds: seconds));

  late TrainingHarness harness;
  late _Monitor monitor;
  late WorkoutHeartRateDrafts drafts;
  late CardioPreferences preferences;
  late Workout workout;
  var busy = false;
  final recorders = <WorkoutHeartRateRecorder>[];

  setUp(() async {
    harness = await TrainingHarness.create(now: start);
    monitor = _Monitor();
    drafts = WorkoutHeartRateDrafts(harness.store);
    preferences = CardioPreferences(store: harness.store);
    busy = false;
    workout = await harness.seedWorkout(title: 'Push', start: start);
  });

  tearDown(() async {
    for (final recorder in recorders) {
      await recorder.close();
    }
    recorders.clear();
    await harness.database.close();
  });

  WorkoutHeartRateRecorder recorderFor(
    Workout workout, {
    bool autoPoll = false,
  }) {
    final recorder = WorkoutHeartRateRecorder(
      workout: workout,
      platform: monitor,
      drafts: drafts,
      preferences: preferences,
      monitorBusy: () => busy,
      autoPoll: autoPoll,
      clock: () => harness.now,
    );
    recorders.add(recorder);
    return recorder;
  }

  Future<Workout> finish(WorkoutHeartRateRecorder recorder) async {
    await recorder.poll();
    return harness.repository.finishWorkout(
      workout.workoutId,
      heartRate: recorder.seriesFor,
    );
  }

  test('startet eine eigene, stille Überwachung und speichert die Reihe '
      'beim Beenden', () async {
    final recorder = recorderFor(workout);
    await recorder.load();

    expect(monitor.started.single.sessionId, workout.workoutId);
    expect(monitor.started.single.alertsEnabled, isFalse);
    expect(monitor.started.single.liveActivityEnabled, isFalse);
    expect(monitor.started.single.warmupSeconds, 0);

    monitor
      ..emit(at(1), 100)
      ..emit(at(6), 108)
      ..emit(at(8), 112)
      ..emit(at(12), 120);
    harness.now = at(20);
    final finished = await finish(recorder);

    expect(
      finished.heartRate,
      WorkoutHeartRate(
        heartRateBpm: [100, 110, 120, 0],
        sensorName: 'Polar H10',
      ),
    );
    expect((await drafts.read())?.workoutId, workout.workoutId);

    await recorder.end();
    expect(await drafts.read(), isNull);
    expect(monitor.stopped, [workout.workoutId]);
  });

  test('scheitert das Speichern beim ersten Beginn, läuft die Aufzeichnung '
      'weiter', () async {
    final failing = _FailingDrafts(harness.store);
    drafts = failing;
    failing.failingWrites = 1;
    final recorder = recorderFor(workout);
    await recorder.load();

    expect(monitor.started.single.sessionId, workout.workoutId);
    monitor
      ..emit(at(1), 100)
      ..emit(at(12), 120);
    harness.now = at(20);
    final finished = await finish(recorder);

    expect(finished.heartRate!.heartRateBpm, [100, 0, 120, 0]);
    expect((await drafts.read())?.workoutId, workout.workoutId);
  });

  test('Ausschalten bei offenem Beginn stoppt die Abfrage', () async {
    await preferences.writeStrengthHeartRate(false);
    final recorder = recorderFor(workout, autoPoll: true);
    await recorder.load();
    expect(recorder.polling, isFalse);
    monitor.failingReads = 2;
    await preferences.writeStrengthHeartRate(true);
    await pumpEventQueue();
    expect(recorder.draft, isNull);
    expect(recorder.polling, isTrue);

    await preferences.writeStrengthHeartRate(false);
    await pumpEventQueue();

    expect(recorder.polling, isFalse);
  });

  test('Uhrwerte, die bis zu 60 s spät ankommen, zählen noch', () async {
    final recorder = recorderFor(workout);
    await recorder.load();
    monitor.emit(at(1), 100);
    harness.now = at(30);
    await recorder.poll();
    // Spät angekommener Wert desselben Intervalls.
    monitor.emit(at(3), 120);
    harness.now = at(50);
    await recorder.poll();
    harness.now = at(70);
    await recorder.poll();

    expect(recorder.draft!.buckets.buckets.first, 110);
  });

  test('liest eine Cardio-Überwachung mit, beendet sie nie und übernimmt '
      'nach deren Ende', () async {
    await monitor.startMonitoring(
      HeartRateMonitoringConfig(
        sessionId: 'cardio-1',
        title: 'Rad',
        startedAtUtc: at(0),
        soundId: 'tick',
      ),
    );
    monitor.emit(at(2), 130);
    final recorder = recorderFor(workout);
    await recorder.load();
    expect(recorder.draft!.monitorSessionId, 'cardio-1');
    monitor.emit(at(7), 140);
    harness.now = at(10);
    await recorder.poll();
    await monitor.stopMonitoring('cardio-1');
    await recorder.poll();
    expect(monitor.started.last.sessionId, workout.workoutId);
    monitor.emit(at(16), 150);
    harness.now = at(20);
    final finished = await finish(recorder);

    expect(finished.heartRate!.heartRateBpm, [130, 140, 0, 150]);
    await recorder.end();
    expect(monitor.stopped, ['cardio-1', workout.workoutId]);
  });

  test('startet nichts ohne gemerkte Quelle oder solange Cardio gleich '
      'übernimmt', () async {
    busy = true;
    final recorder = recorderFor(workout);
    await recorder.load();
    expect(monitor.started, isEmpty);

    busy = false;
    monitor.sensorId = null;
    await recorder.poll();
    expect(monitor.started, isEmpty);

    harness.now = at(20);
    expect((await finish(recorder)).heartRate, isNull);
  });

  test('Schalter aus verwirft Entwurf und eigene Überwachung, an beginnt '
      'neu ab jetzt', () async {
    final recorder = recorderFor(workout);
    await recorder.load();
    monitor.emit(at(1), 100);
    harness.now = at(10);
    await recorder.poll();

    await preferences.writeStrengthHeartRate(false);
    await pumpEventQueue();
    expect(recorder.draft, isNull);
    expect(await drafts.read(), isNull);
    expect(monitor.stopped, [workout.workoutId]);
    harness.now = at(20);
    expect(
      recorder.seriesFor(workout.copyWith(endedAtUtc: () => at(20))),
      isNull,
    );

    await preferences.writeStrengthHeartRate(true);
    await pumpEventQueue();
    expect(monitor.started, hasLength(2));
    monitor.emit(at(22), 120);
    harness.now = at(30);
    final finished = await finish(recorder);
    expect(finished.heartRate!.heartRateBpm, [0, 0, 0, 0, 120, 0]);
  });

  test(
    'Einschalten während einer Cardio-Überwachung zählt erst ab jetzt',
    () async {
      await preferences.writeStrengthHeartRate(false);
      await monitor.startMonitoring(
        HeartRateMonitoringConfig(
          sessionId: 'cardio-1',
          title: 'Rad',
          startedAtUtc: at(0),
          soundId: 'tick',
        ),
      );
      final recorder = recorderFor(workout);
      await recorder.load();
      monitor.emit(at(2), 130);
      monitor.emit(at(7), 135);
      harness.now = at(10);

      await preferences.writeStrengthHeartRate(true);
      await pumpEventQueue();
      expect(recorder.draft!.monitorSessionId, 'cardio-1');
      monitor.emit(at(12), 140);
      harness.now = at(20);
      final finished = await finish(recorder);

      expect(finished.heartRate!.heartRateBpm, [0, 0, 140, 0]);
      expect(monitor.started.map((config) => config.sessionId), ['cardio-1']);
    },
  );

  test('scheitert der Status beim Einschalten, beginnt der nächste Poll '
      'ab dann', () async {
    await preferences.writeStrengthHeartRate(false);
    await monitor.startMonitoring(
      HeartRateMonitoringConfig(
        sessionId: 'cardio-1',
        title: 'Rad',
        startedAtUtc: at(0),
        soundId: 'tick',
      ),
    );
    final recorder = recorderFor(workout);
    await recorder.load();
    monitor.emit(at(2), 130);
    // Einschalten und der Poll direkt danach scheitern.
    monitor.failingReads = 2;
    await preferences.writeStrengthHeartRate(true);
    await pumpEventQueue();
    expect(recorder.draft, isNull);

    monitor.emit(at(7), 135);
    harness.now = at(10);
    await recorder.poll();
    expect(recorder.draft!.monitorSessionId, 'cardio-1');
    monitor.emit(at(12), 140);
    harness.now = at(20);
    final finished = await finish(recorder);

    expect(finished.heartRate!.heartRateBpm, [0, 0, 140, 0]);
  });

  test('scheitert das Speichern beim verspäteten Beginn, läuft die '
      'Aufzeichnung weiter', () async {
    final failing = _FailingDrafts(harness.store);
    drafts = failing;
    await preferences.writeStrengthHeartRate(false);
    await monitor.startMonitoring(
      HeartRateMonitoringConfig(
        sessionId: 'cardio-1',
        title: 'Rad',
        startedAtUtc: at(0),
        soundId: 'tick',
      ),
    );
    final recorder = recorderFor(workout);
    await recorder.load();
    monitor.failingReads = 2;
    await preferences.writeStrengthHeartRate(true);
    await pumpEventQueue();
    expect(recorder.draft, isNull);

    failing.failingWrites = 1;
    harness.now = at(10);
    await recorder.poll();
    expect(recorder.draft!.monitorSessionId, 'cardio-1');
    monitor.emit(at(12), 140);
    harness.now = at(20);
    final finished = await finish(recorder);

    expect(finished.heartRate!.heartRateBpm, [0, 0, 140, 0]);
  });

  test('Ausschalten während des Starts beendet die eben gestartete '
      'Überwachung', () async {
    final gate = Completer<void>();
    monitor.startGate = gate;
    final recorder = recorderFor(workout);
    final loading = recorder.load();
    await pumpEventQueue();
    expect(monitor.started, hasLength(1));

    await preferences.writeStrengthHeartRate(false);
    await pumpEventQueue();
    gate.complete();
    await loading;

    expect(monitor.stopped, [workout.workoutId]);
    expect(monitor.sessionId, isNull);
  });

  test('Abmelden während des Starts beendet die eben gestartete '
      'Überwachung', () async {
    final gate = Completer<void>();
    monitor.startGate = gate;
    final recorder = recorderFor(workout);
    final loading = recorder.load();
    await pumpEventQueue();
    expect(monitor.started, hasLength(1));

    final closing = recorder.close();
    gate.complete();
    await loading;
    await closing;

    expect(monitor.stopped, [workout.workoutId]);
    expect(monitor.sessionId, isNull);
  });

  test('Abmelden während einer Statusabfrage startet keine Überwachung '
      'mehr', () async {
    final gate = Completer<void>();
    monitor.readGate = gate;
    final recorder = recorderFor(workout);
    final loading = recorder.load();
    await pumpEventQueue();

    final closing = recorder.close();
    gate.complete();
    await loading;
    await closing;

    expect(monitor.started, isEmpty);
    expect(monitor.sessionId, isNull);
  });

  test(
    'ausgeschaltet beim Laden: kein Entwurf und keine Überwachung',
    () async {
      await preferences.writeStrengthHeartRate(false);
      final recorder = recorderFor(workout);
      await recorder.load();
      expect(recorder.draft, isNull);
      expect(monitor.started, isEmpty);
    },
  );

  test('Abmelden sichert den Entwurf und beendet die eigene Überwachung; '
      'nach dem Anmelden geht es weiter', () async {
    final first = recorderFor(workout);
    await first.load();
    monitor
      ..emit(at(1), 100)
      ..emit(at(6), 110);
    harness.now = at(8);
    await first.poll();
    await first.close();
    expect(monitor.stopped, [workout.workoutId]);

    final second = recorderFor(workout);
    await second.load();
    expect(monitor.started, hasLength(2));
    monitor.emit(at(11), 120);
    harness.now = at(15);
    final finished = await finish(second);

    expect(finished.heartRate!.heartRateBpm, [100, 110, 120]);
  });

  test('scheitert das Speichern beim Abmelden, endet die Überwachung '
      'trotzdem', () async {
    final failing = _FailingDrafts(harness.store);
    drafts = failing;
    final recorder = recorderFor(workout);
    await recorder.load();
    monitor.emit(at(1), 100);
    harness.now = at(8);
    await recorder.poll();
    failing.failingWrites = 1;

    await recorder.close();

    expect(monitor.stopped, [workout.workoutId]);
  });

  test('ein Entwurf eines anderen Trainings wird verworfen', () async {
    await drafts.write(
      WorkoutHeartRateDraft.start(workoutId: testId(9), startedAtUtc: at(-60)),
    );
    final recorder = recorderFor(workout);
    await recorder.load();
    expect((await drafts.read())!.workoutId, workout.workoutId);
  });

  test(
    'ein fortgesetztes Training setzt die gespeicherte Reihe fort',
    () async {
      harness.now = at(10);
      await harness.repository.finishWorkout(
        workout.workoutId,
        heartRate: (_) => WorkoutHeartRate(heartRateBpm: [90, 95]),
      );
      harness.now = at(20);
      final resumed = await harness.repository.resumeWorkout(workout.workoutId);
      final recorder = recorderFor(resumed);
      await recorder.load();
      monitor.emit(at(21), 130);
      harness.now = at(25);
      final finished = await finish(recorder);

      expect(finished.heartRate!.heartRateBpm, [90, 95, 0, 0, 130]);
    },
  );

  test('ausgeschaltet bleibt die gespeicherte Reihe beim Beenden', () async {
    harness.now = at(10);
    await harness.repository.finishWorkout(
      workout.workoutId,
      heartRate: (_) => WorkoutHeartRate(heartRateBpm: [90, 95]),
    );
    final resumed = await harness.repository.resumeWorkout(workout.workoutId);
    await preferences.writeStrengthHeartRate(false);
    final recorder = recorderFor(resumed);
    await recorder.load();
    harness.now = at(30);
    final finished = await finish(recorder);

    expect(finished.heartRate!.heartRateBpm, [90, 95]);
  });

  group('geänderter Start', () {
    WorkoutHeartRateDraft draftWith(List<int> values) => WorkoutHeartRateDraft(
      workoutId: workout.workoutId,
      buckets: WorkoutHeartRateDraft.start(
        workoutId: workout.workoutId,
        startedAtUtc: start,
        stored: WorkoutHeartRate(heartRateBpm: values),
      ).buckets,
    );

    test('später: die Reihe beginnt am neuen Start', () {
      final series = draftWith([100, 110, 120, 130]).seriesFor(
        workout.copyWith(startedAtUtc: at(10), endedAtUtc: () => at(20)),
      );
      expect(series!.heartRateBpm, [120, 130]);
    });

    test('früher: leere Intervalle davor', () {
      final series = draftWith([100, 110]).seriesFor(
        workout.copyWith(startedAtUtc: at(-10), endedAtUtc: () => at(10)),
      );
      expect(series!.heartRateBpm, [0, 0, 100, 110]);
    });
  });

  group('ActiveWorkoutController', () {
    late ActiveWorkoutController controller;

    setUp(() {
      controller = ActiveWorkoutController(
        harness.repository,
        heartRateRecorders: WorkoutHeartRateRecorderFactory(
          platform: monitor,
          drafts: drafts,
          preferences: preferences,
          clock: () => harness.now,
        ),
      );
    });

    tearDown(() => controller.dispose());

    test('Beenden übergibt die Reihe und beendet die Aufzeichnung', () async {
      await controller.load();
      await pumpEventQueue();
      expect(monitor.started.single.sessionId, workout.workoutId);
      monitor.emit(at(2), 100);
      harness.now = at(10);
      final series = await controller.heartRateForFinish(workout.workoutId);
      final finished = await harness.repository.finishWorkout(
        workout.workoutId,
        heartRate: series,
      );
      await controller.load();
      await pumpEventQueue();

      expect(finished.heartRate!.heartRateBpm, [100, 0]);
      expect(await drafts.read(), isNull);
      expect(monitor.stopped, [workout.workoutId]);
    });

    test('Verwerfen speichert nichts und beendet die Aufzeichnung', () async {
      await controller.load();
      await pumpEventQueue();
      monitor.emit(at(2), 100);
      harness.now = at(10);
      await controller.heartRateForFinish(workout.workoutId);

      await harness.repository.deleteWorkout(workout.workoutId);
      await controller.load();
      await pumpEventQueue();

      expect(await drafts.read(), isNull);
      expect(monitor.stopped, [workout.workoutId]);
    });

    test(
      'ein Entwurf ohne aktives Training wird beim Laden verworfen',
      () async {
        await harness.repository.deleteWorkout(workout.workoutId);
        monitor.sessionId = testId(9);
        await drafts.write(
          WorkoutHeartRateDraft.start(
            workoutId: testId(9),
            startedAtUtc: at(-60),
          ).copyWith(monitorSessionId: () => testId(9)),
        );
        await controller.load();
        await pumpEventQueue();

        expect(await drafts.read(), isNull);
        expect(monitor.stopped, [testId(9)]);
      },
    );
  });
}
