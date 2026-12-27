import Flutter
import Foundation

/// Führt die Tasten der Bedienzeile im Prozess der App aus (#1188): „−“ und „+“ direkt am Zustand
/// der Live-Aktivität, „Satz erledigt“ über Dart, wo die Trainingslogik liegt.
@MainActor
enum GainerLiveSetActions {
  static let commands = GainerLiveSetCommandCenter()

  /// Verbindet die Schlange mit Dart. Vorher eingereihte Befehle holt Dart beim Start selbst ab.
  static func attach(binaryMessenger: FlutterBinaryMessenger) {
    let api = MobileLiveSetFlutterApi(binaryMessenger: binaryMessenger)
    commands.onAvailable = { Task { try? await api.liveSetCommandsAvailable() } }
  }

  static func adjust(sessionId: String, setId: String, field: GainerLiveSetEntry.Field, up: Bool) async {
    guard !commands.isCompleting(sessionId: sessionId, setId: setId) else { return }
    await NativeLiveActivities().adjust(sessionId: sessionId, setId: setId, field: field, up: up)
  }

  /// Sendet die gezeigten Werte an Dart. Ohne Bestätigung sagt die Karte das, statt einen
  /// erledigten Satz zu zeigen.
  static func complete(sessionId: String, setId: String) async {
    let activities = NativeLiveActivities()
    guard let values = activities.shownValues(sessionId: sessionId, setId: setId) else { return }
    let outcome = await commands.submit(sessionId: sessionId, setId: setId, values: values)
    guard outcome == .unconfirmed else { return }
    await activities.markUnconfirmed(sessionId: sessionId, setId: setId)
  }

  static func takeCommands() -> [PlatformLiveSetCommand] {
    commands.take().map { command in
      PlatformLiveSetCommand(
        id: command.id,
        sessionId: command.sessionId,
        setId: command.setId,
        weightKg: command.values.weightKg,
        repetitions: command.values.repetitions.map { Int64($0) },
        durationSeconds: command.values.durationSeconds.map { Int64($0) },
        distanceMeters: command.values.distanceMeters.map { Int64($0) },
        editedAtUtcEpochMilliseconds: command.values.editedAtMs,
        expiresAtUtcEpochMilliseconds: Int64(command.expiresAt.timeIntervalSince1970 * 1000)
      )
    }
  }
}
