## MODIFIED Requirements

### Requirement: Privacy Manifest und Anzeigename

Die iOS-App SHALL auf dem Home-Bildschirm „Gainer“ heißen; übrige Info.plist-Werte MUST nur wie in den Anforderungen dieser Spec geändert werden. Die Privacy Manifeste von Runner und Widget-Extension MUST `NSPrivacyTracking` = false angeben. Das Runner-Manifest MUST die gesammelten Datentypen und die genutzten Required-Reason-APIs vollständig deklarieren, wie in den Szenarien festgelegt.

#### Scenario: Anzeigename
- **GIVEN** die App ist aus `apps/mobile/ios/Runner/Info.plist` gebaut
- **WHEN** der Nutzer den Home-Bildschirm ansieht
- **THEN** heißt die App „Gainer“
- **AND** `CFBundleIdentifier` bleibt `$(PRODUCT_BUNDLE_IDENTIFIER)`

#### Scenario: Runner-Manifest deklariert Datenerhebung ohne Tracking
- **WHEN** das Privacy Manifest des Runners gelesen wird
- **THEN** ist `NSPrivacyTracking` false und `NSPrivacyTrackingDomains` leer
- **AND** es nennt genau `EmailAddress`, `UserID`, `Health`, `Fitness`, `PreciseLocation`, `PhotosorVideos`, `OtherUserContent`, `CustomerSupport` und `OtherDataTypes`, jeweils mit `Linked` = true, `Tracking` = false und dem einzigen Zweck `NSPrivacyCollectedDataTypePurposeAppFunctionality`
- **AND** es nennt UserDefaults mit `CA92.1` und `1C8F.1` sowie Dateizeitstempel mit `C617.1`, weil die gebündelte SQLite kein eigenes Manifest mitbringt

#### Scenario: Widget-Manifest ohne Tracking
- **WHEN** das Privacy Manifest der Widget-Extension gelesen wird
- **THEN** ist `NSPrivacyTracking` false und die Liste der genutzten Required-Reason-APIs bleibt leer

## ADDED Requirements

### Requirement: Standort in Info.plist

Die `Info.plist` des Runners MUST `NSLocationWhenInUseUsageDescription` „Gainer zeichnet während einer Outdoor-Einheit deine Strecke auf, für Karte, Distanz, Tempo und Splits.“ und in `UIBackgroundModes` zusätzlich `location` enthalten; `NSHealthUpdateUsageDescription` MUST Strecken nennen. Eine Freigabe „Immer“ MUST NOT angefragt werden.

#### Scenario: Info.plist
- **WHEN** `apps/mobile/ios/Runner/Info.plist` gelesen wird
- **THEN** enthält sie den Standorttext, `UIBackgroundModes` mit `bluetooth-central`, `audio` und `location` und keinen Schlüssel `NSLocationAlwaysAndWhenInUseUsageDescription`

### Requirement: Datenschutzseite nennt Standort und Strecken

Die Seite `/datenschutz` MUST Strecken von Outdoor-Einheiten als gespeicherte Daten mit Rechtsgrundlage Art. 6 Abs. 1 lit. b nennen, einen Abschnitt „Standort“ nach „Apple Watch“ haben (nur zwischen Start und Ende, auch bei gesperrtem Bildschirm, gelöscht mit der Einheit, Weitergabe an Apple Health, Strava und MCP), Apple (Karten) als Empfänger und die Strecke beim Strava-Export nennen.

#### Scenario: Standortabschnitt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite den Abschnitt „Standort“ nach „Apple Watch“, nennt „Strecken von Outdoor-Einheiten“ unter den gespeicherten Daten mit Art. 6 Abs. 1 lit. b und unter den Empfängern Apple (Karten) mit dem angezeigten Kartenausschnitt
