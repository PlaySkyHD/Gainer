import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_watch_platform.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

void main() {
  test('Zustand geht mit Zeiten in UTC-Millisekunden an die Uhr', () {
    final started = DateTime.utc(2026, 10, 18, 9);
    final restEnds = DateTime.utc(2026, 10, 18, 9, 12, 30);
    final platform = platformWatchState(
      WatchState(
        kind: WatchSessionKind.strength,
        sessionId: 'workout-1',
        title: 'Push B',
        startedAtUtc: started,
        set: const WatchSetState(
          exerciseName: 'Bankdrücken',
          setLabel: 'Satz 2 von 3',
          setId: 's2',
          canComplete: true,
          position: 2,
          count: 3,
          done: [true, false, false],
          targetText: '80 kg × 8',
          nextIsNewExercise: true,
        ),
        rest: WatchRestState(endsAtUtc: restEnds),
        hasSets: true,
        activeEnergyKcal: 164,
      ),
    );

    expect(platform.kind, 'strength');
    expect(platform.sessionId, 'workout-1');
    expect(platform.title, 'Push B');
    expect(
      platform.startedAtUtcEpochMilliseconds,
      started.millisecondsSinceEpoch,
    );
    expect(platform.exerciseName, 'Bankdrücken');
    expect(platform.setLabel, 'Satz 2 von 3');
    expect(platform.setId, 's2');
    expect(platform.targetText, '80 kg × 8');
    expect(platform.canCompleteSet, isTrue);
    expect(
      platform.restEndsAtUtcEpochMilliseconds,
      restEnds.millisecondsSinceEpoch,
    );
    expect(platform.restRemainingSeconds, isNull);
    expect(platform.zones, isEmpty);
    expect(platform.setPosition, 2);
    expect(platform.setCount, 3);
    expect(platform.setsDone, [true, false, false]);
    expect(platform.isWarmup, isFalse);
    expect(platform.nextIsNewExercise, isTrue);
    expect(platform.hasSets, isTrue);
    expect(platform.allSetsDone, isFalse);
    expect(platform.activeEnergyKcal, 164);
    expect(platform.distanceMeters, isNull);
  });

  test('Cardio-Zustand trägt die Zonen, leer trägt nichts', () {
    final cardio = platformWatchState(
      const WatchState(
        kind: WatchSessionKind.cardio,
        sessionId: 'cardio-1',
        zones: [WatchZone(number: 2, lowerBpm: 114, upperBpm: 133)],
      ),
    );
    expect(cardio.kind, 'cardio');
    final zone = cardio.zones!.single;
    expect((zone.number, zone.lowerBpm, zone.upperBpm), (2, 114, 133));
    expect(cardio.canCompleteSet, isFalse);

    expect(cardio.pausedAtUtcEpochMilliseconds, isNull);
    expect(cardio.pausedSeconds, 0);
    // Satzfelder gehören nur zum Krafttraining.
    expect(cardio.hasSets, isNull);
    expect(cardio.allSetsDone, isNull);
    expect(cardio.setsDone, isNull);

    final pausedAt = DateTime.utc(2026, 12, 9, 18, 10);
    final paused = platformWatchState(
      WatchState(
        kind: WatchSessionKind.cardio,
        sessionId: 'cardio-1',
        pausedAtUtc: pausedAt,
        pausedSeconds: 140,
      ),
    );
    expect(
      paused.pausedAtUtcEpochMilliseconds,
      pausedAt.millisecondsSinceEpoch,
    );
    expect(paused.pausedSeconds, 140);

    final measured = platformWatchState(
      const WatchState(
        kind: WatchSessionKind.cardio,
        sessionId: 'cardio-1',
        activeEnergyKcal: 212,
        distanceMeters: 3421,
      ),
    );
    expect(measured.activeEnergyKcal, 212);
    expect(measured.distanceMeters, 3421);

    final idle = platformWatchState(WatchState.idle);
    expect(idle.kind, 'idle');
    expect(idle.sessionId, isNull);
    expect(idle.startedAtUtcEpochMilliseconds, isNull);
  });

  test('Befehle der Uhr: bekannte Art mit Session-ID, sonst verworfen', () {
    final complete = watchCommandFrom(
      PlatformWatchCommand(
        type: 'completeSet',
        sessionId: 'workout-1',
        setId: 's1',
      ),
    )!;
    expect(complete.type, WatchCommandType.completeSet);
    expect(complete.sessionId, 'workout-1');
    expect(complete.setId, 's1');

    final end = watchCommandFrom(
      PlatformWatchCommand(type: 'end', sessionId: 'cardio-1'),
    )!;
    expect(end.type, WatchCommandType.end);
    expect(end.setId, isNull);

    final pause = watchCommandFrom(
      PlatformWatchCommand(type: 'pause', sessionId: 'cardio-1'),
    )!;
    expect(pause.type, WatchCommandType.pause);
    final resume = watchCommandFrom(
      PlatformWatchCommand(type: 'resume', sessionId: 'cardio-1'),
    )!;
    expect(resume.type, WatchCommandType.resume);

    final endRest = watchCommandFrom(
      PlatformWatchCommand(
        type: 'endRest',
        sessionId: 'workout-1',
        deltaSeconds: 15,
      ),
    )!;
    expect(endRest.type, WatchCommandType.endRest);
    expect(endRest.deltaSeconds, isNull);

    expect(
      watchCommandFrom(PlatformWatchCommand(type: 'skip', sessionId: 'x')),
      isNull,
    );
    expect(
      watchCommandFrom(PlatformWatchCommand(type: 'end', sessionId: '')),
      isNull,
    );
  });

  test('„±15 s“ gilt nur mit genau 15 Sekunden', () {
    WatchCommand? adjust(int? delta) => watchCommandFrom(
      PlatformWatchCommand(
        type: 'adjustRest',
        sessionId: 'workout-1',
        deltaSeconds: delta,
      ),
    );

    expect(adjust(15)?.deltaSeconds, 15);
    expect(adjust(-15)?.deltaSeconds, -15);
    expect(adjust(15)?.type, WatchCommandType.adjustRest);
    expect(adjust(60), isNull);
    expect(adjust(0), isNull);
    expect(adjust(null), isNull);
  });

  test('Satzpunkte und Status trägt nur das Krafttraining', () {
    final done = platformWatchState(
      const WatchState(
        kind: WatchSessionKind.strength,
        sessionId: 'workout-1',
        hasSets: true,
        allSetsDone: true,
      ),
    );
    expect(done.hasSets, isTrue);
    expect(done.allSetsDone, isTrue);
    expect(done.setPosition, isNull);

    final warmup = platformWatchState(
      const WatchState(
        kind: WatchSessionKind.strength,
        sessionId: 'workout-1',
        hasSets: true,
        set: WatchSetState(
          exerciseName: 'Kniebeuge',
          setLabel: 'Satz 1 von 4',
          setId: 'w1',
          canComplete: false,
          position: 1,
          count: 4,
          done: [false, false, false, false],
          isWarmup: true,
        ),
      ),
    );
    expect(warmup.isWarmup, isTrue);
    expect(warmup.targetText, isNull);
    expect(warmup.allSetsDone, isFalse);
  });

  test('Werte-Eingabe geht mit Übungsart, Einheit und Zeit an die Uhr', () {
    final changed = DateTime.utc(2026, 12, 10, 9, 15);
    WatchState strength(WatchSetInput? input) => WatchState(
      kind: WatchSessionKind.strength,
      sessionId: 'workout-1',
      set: WatchSetState(
        exerciseName: 'Dips',
        setLabel: 'Satz 1 von 3',
        setId: 's1',
        canComplete: true,
        position: 1,
        count: 3,
        done: const [false, false, false],
        input: input,
      ),
      hasSets: true,
    );

    final input = platformWatchState(
      strength(
        WatchSetInput(
          exerciseKind: ExerciseKind.bodyweightLoaded,
          weightUnit: WeightUnit.lbs,
          weightKg: 10,
          repetitions: 8,
          previousText: '10 × 8',
          valuesChangedAtUtc: changed,
        ),
      ),
    ).setInput!;
    expect(input.exerciseKind, 'bodyweightLoaded');
    expect(input.weightUnit, 'lbs');
    expect(input.weightKg, 10);
    expect(input.repetitions, 8);
    expect(input.previousText, '10 × 8');
    expect(
      input.valuesChangedAtUtcEpochMilliseconds,
      changed.millisecondsSinceEpoch,
    );

    expect(platformWatchState(strength(null)).setInput, isNull);
  });

  test('„Satz erledigt“ trägt die Werte der Uhr, andere Befehle nicht', () {
    final edited = DateTime.utc(2026, 12, 10, 9, 16);
    final complete = watchCommandFrom(
      PlatformWatchCommand(
        type: 'completeSet',
        sessionId: 'workout-1',
        setId: 's1',
        weightKg: 82.5,
        repetitions: 7,
        editedAtUtcEpochMilliseconds: edited.millisecondsSinceEpoch,
      ),
    )!;
    expect(complete.values?.weightKg, 82.5);
    expect(complete.values?.repetitions, 7);
    expect(complete.values?.editedAtUtc, edited);

    final unturned = watchCommandFrom(
      PlatformWatchCommand(
        type: 'completeSet',
        sessionId: 'workout-1',
        setId: 's1',
        repetitions: 10,
        editedAtUtcEpochMilliseconds: 0,
      ),
    )!;
    expect(unturned.values?.weightKg, isNull);
    expect(unturned.values?.repetitions, 10);
    expect(unturned.values?.editedAtUtc, isNull);

    // Ältere Uhr: „Satz erledigt“ ohne Werte.
    final old = watchCommandFrom(
      PlatformWatchCommand(type: 'completeSet', sessionId: 'workout-1'),
    )!;
    expect(old.values, isNull);

    final end = watchCommandFrom(
      PlatformWatchCommand(type: 'end', sessionId: 'workout-1', repetitions: 8),
    )!;
    expect(end.values, isNull);
  });
}
