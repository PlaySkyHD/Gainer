import AppIntents
import Foundation

// Tasten der Bedienzeile in der Trainings-Live-Aktivität (#1188). iOS führt sie im Prozess der
// App aus, ohne sie zu öffnen. App und Widget übersetzen diese Datei; `GainerLiveSetActions`
// gibt es deshalb in beiden Targets, wirksam nur in der App.
//
// `alwaysAllowed` steht ausdrücklich da: Der Nutzer hakt Sätze ohne Entsperren ab.

/// „−“ und „+“ an einem Wert des gezeigten Satzes.
struct GainerAdjustLiveSetIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Satzwert anpassen"
  static let isDiscoverable = false
  static let openAppWhenRun = false
  static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Training") var sessionId: String
  @Parameter(title: "Satz") var setId: String
  @Parameter(title: "Feld") var field: String
  @Parameter(title: "Erhöhen") var up: Bool

  init() {}

  init(sessionId: String, setId: String, field: GainerLiveSetEntry.Field, up: Bool) {
    self.sessionId = sessionId
    self.setId = setId
    self.field = field.rawValue
    self.up = up
  }

  func perform() async throws -> some IntentResult {
    if let field = GainerLiveSetEntry.Field(rawValue: field) {
      await GainerLiveSetActions.adjust(sessionId: sessionId, setId: setId, field: field, up: up)
    }
    return .result()
  }
}

/// „Satz erledigt“ für genau den gezeigten Satz.
struct GainerCompleteLiveSetIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Satz erledigt"
  static let isDiscoverable = false
  static let openAppWhenRun = false
  static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Training") var sessionId: String
  @Parameter(title: "Satz") var setId: String

  init() {}

  init(sessionId: String, setId: String) {
    self.sessionId = sessionId
    self.setId = setId
  }

  func perform() async throws -> some IntentResult {
    await GainerLiveSetActions.complete(sessionId: sessionId, setId: setId)
    return .result()
  }
}
