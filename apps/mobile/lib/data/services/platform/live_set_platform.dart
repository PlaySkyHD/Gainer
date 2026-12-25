import 'watch_platform.dart';

/// Unterste Zeile der Trainings-Live-Aktivität (#1188). Ohne sie zeigt die
/// Karte nur Status und Zeiten.
sealed class LiveSetControls {
  const LiveSetControls();
}

/// Der nächste offene Satz mit seinen Startwerten. Machen sie ihn nicht
/// vollständig, verweist die Karte in die App.
class LiveSetEntry extends LiveSetControls {
  const LiveSetEntry({required this.setId, required this.input});

  final String setId;

  /// Dieselben Startwerte und Regeln wie auf der Apple Watch.
  final WatchSetInput input;

  @override
  bool operator ==(Object other) =>
      other is LiveSetEntry && other.setId == setId && other.input == input;

  @override
  int get hashCode => Object.hash(setId, input);
}

/// Es gibt Sätze, aber keinen offenen mehr.
class LiveSetsDone extends LiveSetControls {
  const LiveSetsDone();

  @override
  bool operator ==(Object other) => other is LiveSetsDone;

  @override
  int get hashCode => (LiveSetsDone).hashCode;
}

/// „Satz erledigt“ der Live-Aktivität. Gilt nur für das Training [workoutId]
/// und den Satz [setId]; die Prüfung macht der Empfänger.
class LiveSetCommand {
  const LiveSetCommand({
    required this.id,
    required this.workoutId,
    required this.setId,
    required this.values,
    this.expiresAtUtc,
  });

  /// Kennung für [LiveSetCommandPlatform.finishCommand].
  final String id;
  final String workoutId;
  final String setId;

  /// Die gezeigten Werte und die Zeit der letzten Anpassung auf der Karte.
  final WatchSetValues values;

  /// Ende der Wartezeit von iOS: Danach steht auf der Karte „Nicht bestätigt“,
  /// und der Befehl darf nichts mehr ändern.
  final DateTime? expiresAtUtc;
}

/// Befehle der Live-Aktivität. iOS wartet auf [finishCommand] und zeigt ohne
/// Bestätigung „Nicht bestätigt“. Ein nicht rechtzeitig abgeholter Befehl
/// verfällt in Swift.
abstract interface class LiveSetCommandPlatform {
  Stream<void> get commandsAvailable;

  /// Liefert und leert die wartenden Befehle.
  Future<List<LiveSetCommand>> takeCommands();

  /// Meldet das Ergebnis; ohne [confirmed] ist der Satz nicht gespeichert.
  Future<void> finishCommand(String id, {required bool confirmed});
}
