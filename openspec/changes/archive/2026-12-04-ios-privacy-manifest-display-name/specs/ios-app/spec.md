## ADDED Requirements

### Requirement: Privacy Manifest und Anzeigename

Die iOS-App SHALL auf dem Home-Bildschirm „Gainer“ heißen; übrige Info.plist-Werte MUST unverändert bleiben. Die Privacy Manifeste von Runner und Widget-Extension MUST `NSPrivacyTracking` = false angeben. Das Runner-Manifest MUST die gesammelten Datentypen und die genutzten Required-Reason-APIs vollständig deklarieren, wie in den Szenarien festgelegt.

#### Scenario: Anzeigename
- **GIVEN** die App ist aus `apps/mobile/ios/Runner/Info.plist` gebaut
- **WHEN** der Nutzer den Home-Bildschirm ansieht
- **THEN** heißt die App „Gainer“
- **AND** `CFBundleIdentifier` bleibt `$(PRODUCT_BUNDLE_IDENTIFIER)`

#### Scenario: Runner-Manifest deklariert Datenerhebung ohne Tracking
- **WHEN** das Privacy Manifest des Runners gelesen wird
- **THEN** ist `NSPrivacyTracking` false und `NSPrivacyTrackingDomains` leer
- **AND** es nennt genau `EmailAddress`, `UserID`, `Health`, `Fitness`, `PhotosorVideos`, `OtherUserContent` und `OtherDataTypes`, jeweils mit `Linked` = true, `Tracking` = false und dem einzigen Zweck `NSPrivacyCollectedDataTypePurposeAppFunctionality`
- **AND** es nennt UserDefaults mit `CA92.1` und `1C8F.1` sowie Dateizeitstempel mit `C617.1`, weil die gebündelte SQLite kein eigenes Manifest mitbringt

#### Scenario: Widget-Manifest ohne Tracking
- **WHEN** das Privacy Manifest der Widget-Extension gelesen wird
- **THEN** ist `NSPrivacyTracking` false und die Liste der genutzten Required-Reason-APIs bleibt leer
