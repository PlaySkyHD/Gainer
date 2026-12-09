import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_watch_platform.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';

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
          targetText: '80 kg × 8',
        ),
        rest: WatchRestState(endsAtUtc: restEnds),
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

    expect(
      watchCommandFrom(PlatformWatchCommand(type: 'skip', sessionId: 'x')),
      isNull,
    );
    expect(
      watchCommandFrom(PlatformWatchCommand(type: 'end', sessionId: '')),
      isNull,
    );
  });
}
