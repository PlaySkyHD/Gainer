## ADDED Requirements

### Requirement: Xcode-Version für App Store Connect

Simulator-Build, signierter Build und TestFlight-Upload MUST mit einer festgelegten Xcode-Version laufen, deren iOS-SDK App Store Connect für Uploads verlangt; derzeit Xcode 27.1 mit iOS-27-SDK auf dem GitHub-Runner `xcode-27`. Alle macOS-Jobs MUST dasselbe Runner-Image nutzen.

#### Scenario: Pull Request baut mit iOS-27-SDK
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Job „iOS Simulator build and XCTest“ läuft
- **THEN** wählt er die in `toolchain.json` festgelegte Xcode-Version 27.1 auf dem Runner `xcode-27` und listet das SDK `iphoneos27.1`

#### Scenario: Festgelegtes Xcode fehlt
- **GIVEN** das Runner-Image enthält die festgelegte Xcode-Version nicht
- **WHEN** ein macOS-Job Xcode auswählt
- **THEN** bricht der Job mit einem Fehler ab, statt mit einer anderen Xcode-Version zu bauen

#### Scenario: TestFlight-Upload ohne SDK-Warnung
- **GIVEN** ein manueller TestFlight-Lauf von `main`
- **WHEN** der Build hochgeladen wird
- **THEN** ist er mit dem iOS-27-SDK gebaut und App Store Connect meldet kein ITMS-90725
