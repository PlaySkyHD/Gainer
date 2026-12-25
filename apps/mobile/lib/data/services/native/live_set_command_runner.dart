import 'dart:async';

import '../platform/live_set_platform.dart';
import 'training_live_activity_coordinator.dart';
import 'workout_set_commands.dart';

/// Führt „Satz erledigt“ der Live-Aktivität für das aktive Training des Kontos
/// aus (#1188) und bestätigt es iOS erst, wenn Satz, Pause und neue Anzeige
/// fertig sind: Danach darf iOS die App wieder anhalten.
class LiveSetCommandRunner {
  LiveSetCommandRunner({
    required this.platform,
    required this.commands,
    required this.liveActivity,
    required this.isSessionActive,
    this.restTimeout = const Duration(seconds: 2),
  });

  final LiveSetCommandPlatform platform;
  final WorkoutSetCommands commands;
  final TrainingLiveActivityCoordinator liveActivity;
  final bool Function() isSessionActive;

  /// Längste Wartezeit auf den Pausenstart; eine offene Berechtigungsfrage
  /// für Mitteilungen darf die Bestätigung nicht aufhalten.
  final Duration restTimeout;

  StreamSubscription<void>? _subscription;
  bool _disposed = false;
  bool _draining = false;
  bool _drainAgain = false;

  /// Startet den Empfang. Aufrufen, nachdem das aktive Training geladen und
  /// die Live-Aktivität aktiviert ist.
  void activate() {
    if (_disposed || _subscription != null) return;
    _subscription = platform.commandsAvailable.listen(
      (_) => unawaited(drain()),
    );
    unawaited(drain());
  }

  /// Holt die wartenden Befehle und führt sie nacheinander aus.
  Future<void> drain() async {
    if (_draining) {
      _drainAgain = true;
      return;
    }
    _draining = true;
    try {
      do {
        _drainAgain = false;
        if (_disposed || !isSessionActive()) return;
        for (final command in await platform.takeCommands()) {
          await _execute(command);
        }
      } while (_drainAgain);
    } on Object {
      // Ohne Antwort zeigt die Karte „Nicht bestätigt“.
    } finally {
      _draining = false;
    }
  }

  Future<void> _execute(LiveSetCommand command) async {
    var outcome = SetCommandOutcome.failed;
    try {
      outcome = await commands.run(command.workoutId, () => _complete(command));
      if (outcome == SetCommandOutcome.recorded) {
        await commands.restUpdated.timeout(restTimeout, onTimeout: () {});
      }
    } on Object {
      // Ein Fehler nach dem Speichern (Pause) ändert den Ausgang nicht.
    }
    if (_disposed) return;
    // Auch ohne Änderung neu senden: Ein veralteter Befehl kam von einer
    // veralteten Anzeige.
    await liveActivity.refresh();
    await platform.finishCommand(
      command.id,
      confirmed: outcome != SetCommandOutcome.failed,
    );
  }

  Future<SetCommandOutcome> _complete(LiveSetCommand command) async {
    if (_disposed || !isSessionActive() || !liveActivity.offersSetControls) {
      return SetCommandOutcome.rejected;
    }
    return commands.complete(
      command.workoutId,
      command.setId,
      command.values,
      onlyOpen: true,
      expiresAt: command.expiresAtUtc,
    );
  }

  /// Beendet den Empfang beim Abmelden oder Kontowechsel.
  Future<void> dispose() async {
    _disposed = true;
    await _subscription?.cancel();
    _subscription = null;
  }
}
