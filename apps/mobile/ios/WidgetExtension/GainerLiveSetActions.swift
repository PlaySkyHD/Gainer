import Foundation

/// Gegenpart zur App: iOS führt einen `LiveActivityIntent` immer im Prozess der App aus, die
/// Extension braucht den Typ nur zum Übersetzen der Intents.
enum GainerLiveSetActions {
  static func adjust(sessionId _: String, setId _: String, field _: GainerLiveSetEntry.Field, up _: Bool) async {}

  static func complete(sessionId _: String, setId _: String) async {}
}
