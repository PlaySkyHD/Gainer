## ADDED Requirements

### Requirement: Watch-App im Build

Die iOS-App SHALL die Gainer-Watch-App (watchOS 10+) als eingebettete Companion-App mit der Bundle-ID `<App-ID>.watchkitapp` enthalten. Der Simulator-Build der CI MUST die Watch-App mitbauen und prüfen, dass sie eingebettet ist. Die Watch-App MUST ein eigenes Privacy Manifest (Gesundheit und Fitness für die App-Funktion, kein Tracking) und Health-Texte haben.

#### Scenario: Pull Request mit Watch-App
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Simulator-Build läuft
- **THEN** enthält `Runner.app/Watch/GainerWatch.app` eine `Info.plist` mit `WKApplication`, und der Build scheitert, wenn sie fehlt

### Requirement: Watch-Profil im Signier-Job

Der Signier-Job MUST ein drittes Provisioning-Profil aus `IOS_WATCH_PROVISIONING_PROFILE_BASE64` verlangen und wie das Widget-Profil auf Team und Bundle-ID prüfen, zusätzlich auf HealthKit. Eine gesetzte Variable `IOS_WATCH_BUNDLE_ID` MUST der App-ID plus `.watchkitapp` entsprechen.

#### Scenario: Watch-Profil fehlt
- **GIVEN** das Environment `ios-beta` ohne `IOS_WATCH_PROVISIONING_PROFILE_BASE64`
- **WHEN** der Signier-Job läuft
- **THEN** bricht er vor dem Build mit dem Namen des fehlenden Secrets ab

#### Scenario: Falsches Watch-Profil
- **GIVEN** ein Watch-Profil für eine andere Bundle-ID oder ohne HealthKit
- **WHEN** der Signier-Job die Profile prüft
- **THEN** bricht er mit „Watch provisioning profile …“ ab
