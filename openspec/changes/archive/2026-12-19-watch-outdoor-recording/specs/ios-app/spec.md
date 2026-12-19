## MODIFIED Requirements

### Requirement: Watch-App im Build

Die iOS-App SHALL die Gainer-Watch-App (watchOS 10+) als eingebettete Companion-App mit der Bundle-ID `<App-ID>.watchkitapp` enthalten. Der Simulator-Build der CI MUST die Watch-App mitbauen und prüfen, dass sie eingebettet ist. Die Watch-App MUST ein eigenes Privacy Manifest (Gesundheit, Fitness und genauer Standort für die App-Funktion, kein Tracking) und Health-Texte haben.

#### Scenario: Pull Request mit Watch-App
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Simulator-Build läuft
- **THEN** enthält `Runner.app/Watch/GainerWatch.app` eine `Info.plist` mit `WKApplication`, und der Build scheitert, wenn sie fehlt

## ADDED Requirements

### Requirement: Standort in der Info.plist der Watch-App

Die `Info.plist` der Watch-App MUST `NSLocationWhenInUseUsageDescription` „Gainer zeichnet während einer Outdoor-Einheit auf der Uhr deine Strecke auf, für Distanz, Tempo und Splits.“ und `UIBackgroundModes` mit `location` neben `WKBackgroundModes` `workout-processing` enthalten. Eine Freigabe „Immer“ MUST NOT angefragt werden.

#### Scenario: Info.plist der Uhr
- **WHEN** `apps/mobile/ios/GainerWatch/Info.plist` gelesen wird
- **THEN** enthält sie den Standorttext, `UIBackgroundModes` mit `location`, `WKBackgroundModes` mit `workout-processing` und keinen Schlüssel `NSLocationAlwaysAndWhenInUseUsageDescription`

### Requirement: Datenschutzseite nennt Aufzeichnung auf der Uhr

Der Abschnitt „Apple Watch“ auf `/datenschutz` MUST nennen, dass die Uhr bei einer auf ihr gestarteten Outdoor-Einheit den genauen Standort nur zwischen Start und Ende liest, die Einheit mit Strecke, Puls und Energie bis zur Bestätigung durch das iPhone speichert, sie dorthin überträgt und danach löscht, und dass sie kein eigenes Training in Apple Health anlegt.

#### Scenario: Abschnitt Apple Watch
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält der Abschnitt „Apple Watch“ den Satz „Startest du eine Outdoor-Einheit auf der Uhr, liest sie deinen genauen Standort nur zwischen Start und Ende.“ und nennt Speichern bis zur Bestätigung durch das iPhone und das anschließende Löschen
