import 'dart:async';

import 'generated/mobile_platform_api.dart';
import 'watch_platform.dart';
import 'watch_recording_platform.dart';

/// [WatchPlatform] und [WatchRecordingPlatform] über Pigeon. Die Rückmeldungen
/// neuer Befehle und Aufzeichnungen melden sich erst beim ersten Zuhörer an.
class PigeonWatchPlatform
    implements
        WatchPlatform,
        WatchRecordingPlatform,
        MobileWatchFlutterApi,
        MobileWatchRecordingFlutterApi {
  PigeonWatchPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;
  late final StreamController<void> _commands = StreamController.broadcast(
    onListen: () => MobileWatchFlutterApi.setUp(this),
  );

  late final StreamController<void> _recordings = StreamController.broadcast(
    onListen: () => MobileWatchRecordingFlutterApi.setUp(this),
  );

  @override
  Stream<void> get commandsAvailable => _commands.stream;

  @override
  Stream<void> get recordingsAvailable => _recordings.stream;

  @override
  Future<void> watchRecordingsAvailable() async => _recordings.add(null);

  @override
  Future<List<String>> takeRecordings() => _api.takeWatchRecordings();

  @override
  Future<void> confirm(String id) => _api.confirmWatchRecording(id);

  @override
  Future<void> watchCommandsAvailable() async => _commands.add(null);

  @override
  Future<WatchAvailability> readAvailability() async {
    final value = await _api.readWatchAvailability();
    return WatchAvailability(
      supported: value.supported,
      paired: value.paired,
      appInstalled: value.appInstalled,
      reachable: value.reachable,
    );
  }

  @override
  Future<bool> startWorkout(WatchWorkoutKind kind, {String? activityType}) =>
      _api.startWatchWorkout(kind.name, activityType);

  @override
  Future<void> updateState(WatchState state) =>
      _api.updateWatchState(platformWatchState(state));

  @override
  Future<List<WatchCommand>> takeCommands() async => [
    for (final command in await _api.takeWatchCommands())
      ?watchCommandFrom(command),
  ];

  @override
  Future<HeartRateVariabilityReading?> readLatestHeartRateVariability({
    required DateTime since,
  }) async {
    final value = await _api.readLatestHeartRateVariability(
      since.toUtc().millisecondsSinceEpoch,
    );
    if (value == null) return null;
    return HeartRateVariabilityReading(
      sdnnMs: value.sdnnMs,
      endedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        value.endedAtUtcEpochMilliseconds,
        isUtc: true,
      ),
    );
  }
}

/// Zustand im Pigeon-Format.
PlatformWatchState platformWatchState(WatchState state) => PlatformWatchState(
  kind: state.kind.name,
  sessionId: state.sessionId,
  title: state.title,
  startedAtUtcEpochMilliseconds: state.startedAtUtc
      ?.toUtc()
      .millisecondsSinceEpoch,
  zones: [
    for (final zone in state.zones)
      PlatformWatchZone(
        number: zone.number,
        lowerBpm: zone.lowerBpm,
        upperBpm: zone.upperBpm,
      ),
  ],
  exerciseName: state.set?.exerciseName,
  setLabel: state.set?.setLabel,
  targetText: state.set?.targetText,
  setId: state.set?.setId,
  canCompleteSet: state.set?.canComplete ?? false,
  restEndsAtUtcEpochMilliseconds: state.rest?.endsAtUtc
      ?.toUtc()
      .millisecondsSinceEpoch,
  restRemainingSeconds: state.rest?.pausedRemainingSeconds,
  pausedAtUtcEpochMilliseconds: state.pausedAtUtc
      ?.toUtc()
      .millisecondsSinceEpoch,
  pausedSeconds: state.kind == WatchSessionKind.cardio
      ? state.pausedSeconds
      : null,
  setPosition: state.set?.position,
  setCount: state.set?.count,
  setsDone: state.set?.done,
  isWarmup: state.set?.isWarmup,
  nextIsNewExercise: state.set?.nextIsNewExercise,
  allSetsDone: state.hasSets == null ? null : state.allSetsDone,
  hasSets: state.hasSets,
  activeEnergyKcal: state.activeEnergyKcal,
  distanceMeters: state.distanceMeters,
  setInput: platformWatchSetInput(state.set?.input),
);

/// Startwerte im Pigeon-Format, für Uhr und Live-Aktivität.
PlatformWatchSetInput? platformWatchSetInput(WatchSetInput? input) {
  if (input == null) return null;
  return PlatformWatchSetInput(
    exerciseKind: input.exerciseKind.wireValue,
    weightUnit: input.weightUnit.name,
    weightKg: input.weightKg,
    repetitions: input.repetitions,
    durationSeconds: input.measured.durationSeconds,
    distanceMeters: input.measured.distanceMeters,
    previousText: input.previousText,
    valuesChangedAtUtcEpochMilliseconds: input.valuesChangedAtUtc
        ?.toUtc()
        .millisecondsSinceEpoch,
  );
}

/// Befehl aus dem Pigeon-Format; null bei unbekannter Art, leerer ID oder
/// einer Verschiebung des Pausentimers um etwas anderes als ±15 s.
WatchCommand? watchCommandFrom(PlatformWatchCommand command) {
  final type = WatchCommandType.values
      .where((value) => value.name == command.type)
      .firstOrNull;
  if (type == null || command.sessionId.isEmpty) return null;
  final delta = command.deltaSeconds;
  if (type == WatchCommandType.adjustRest &&
      delta?.abs() != watchRestStepSeconds) {
    return null;
  }
  return WatchCommand(
    type: type,
    sessionId: command.sessionId,
    setId: command.setId,
    deltaSeconds: type == WatchCommandType.adjustRest ? delta : null,
    values: type == WatchCommandType.completeSet ? _setValues(command) : null,
  );
}

/// Werte von „Satz erledigt“; null, wenn die Uhr keine sendet.
WatchSetValues? _setValues(PlatformWatchCommand command) {
  final edited = command.editedAtUtcEpochMilliseconds;
  if (command.weightKg == null &&
      command.repetitions == null &&
      command.durationSeconds == null &&
      command.distanceMeters == null) {
    return null;
  }
  return WatchSetValues(
    weightKg: command.weightKg,
    repetitions: command.repetitions,
    durationSeconds: command.durationSeconds,
    distanceMeters: command.distanceMeters,
    editedAtUtc: edited == null || edited <= 0
        ? null
        : DateTime.fromMillisecondsSinceEpoch(edited, isUtc: true),
  );
}
