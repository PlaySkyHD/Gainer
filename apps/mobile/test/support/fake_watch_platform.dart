import 'dart:async';

import 'package:gainer_mobile/data/services/platform/watch_platform.dart';

/// Uhr ohne WatchConnectivity: merkt gesendete Zustände und Starts, liefert
/// eingereihte Befehle und einen festen SDNN-Wert.
class FakeWatchPlatform implements WatchPlatform {
  WatchAvailability availability = const WatchAvailability(
    supported: true,
    paired: true,
    appInstalled: true,
    reachable: true,
  );
  final states = <WatchState>[];
  final starts = <(WatchWorkoutKind, String?)>[];
  final queued = <WatchCommand>[];
  final _available = StreamController<void>.broadcast();
  bool startResult = true;
  var authorizations = 0;
  HeartRateVariabilityReading? hrv;
  DateTime? hrvSince;

  WatchState? get last => states.isEmpty ? null : states.last;

  /// Reiht einen Befehl ein und meldet ihn wie die native Seite.
  void send(WatchCommand command) {
    queued.add(command);
    _available.add(null);
  }

  @override
  Future<WatchAvailability> readAvailability() async => availability;

  @override
  Future<bool> startWorkout(
    WatchWorkoutKind kind, {
    String? activityType,
  }) async {
    starts.add((kind, activityType));
    return startResult;
  }

  @override
  Future<void> updateState(WatchState state) async => states.add(state);

  @override
  Future<List<WatchCommand>> takeCommands() async {
    final commands = List.of(queued);
    queued.clear();
    return commands;
  }

  @override
  Stream<void> get commandsAvailable => _available.stream;

  @override
  Future<void> requestHeartRateVariabilityAuthorization() async =>
      authorizations++;

  @override
  Future<HeartRateVariabilityReading?> readLatestHeartRateVariability({
    required DateTime since,
  }) async {
    hrvSince = since;
    return hrv;
  }
}
