import 'dart:async';

import 'generated/mobile_platform_api.dart';
import 'live_set_platform.dart';
import 'watch_platform.dart';

/// [LiveSetCommandPlatform] über Pigeon. Die Rückmeldung neuer Befehle meldet
/// sich erst beim ersten Zuhörer an.
class PigeonLiveSetPlatform
    implements LiveSetCommandPlatform, MobileLiveSetFlutterApi {
  PigeonLiveSetPlatform({required this._api});

  final MobilePlatformApi _api;
  late final StreamController<void> _commands = StreamController.broadcast(
    onListen: () => MobileLiveSetFlutterApi.setUp(this),
  );

  @override
  Stream<void> get commandsAvailable => _commands.stream;

  @override
  Future<void> liveSetCommandsAvailable() async => _commands.add(null);

  @override
  Future<List<LiveSetCommand>> takeCommands() async => [
    for (final command in await _api.takeLiveSetCommands())
      LiveSetCommand(
        id: command.id,
        workoutId: command.sessionId,
        setId: command.setId,
        expiresAtUtc: _utc(command.expiresAtUtcEpochMilliseconds),
        values: WatchSetValues(
          weightKg: command.weightKg,
          repetitions: command.repetitions,
          durationSeconds: command.durationSeconds,
          distanceMeters: command.distanceMeters,
          editedAtUtc: _utc(command.editedAtUtcEpochMilliseconds),
        ),
      ),
  ];

  @override
  Future<void> finishCommand(String id, {required bool confirmed}) =>
      _api.finishLiveSetCommand(id, confirmed);

  static DateTime? _utc(int? milliseconds) =>
      milliseconds == null || milliseconds <= 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}
