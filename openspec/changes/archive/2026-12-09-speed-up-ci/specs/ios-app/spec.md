## ADDED Requirements

### Requirement: Keine doppelten Builds und Prüfungen in der iOS-CI

Der Job „iOS Simulator build“ MUST App, Erweiterungen und Testbundle einmal bauen. Der Job „iOS Simulator XCTest“ MUST den Simulator auf einem eigenen Runner booten, während gebaut wird, und die gebauten Produkte ohne erneuten Build ausführen. Der signierte Build MUST auf beide Jobs, Flutter-Checks und Flutter-Tests desselben Commits warten und MUST deren Prüfungen nicht wiederholen.

#### Scenario: XCTests ohne zweiten Build
- **GIVEN** der Job „iOS Simulator build“ hat App, Erweiterungen und Testbundle gebaut und hochgeladen
- **WHEN** die XCTests auf dem gebooteten Simulator laufen
- **THEN** nutzen sie die gebauten Produkte mit `test-without-building`
- **AND** fehlt das Testbundle, scheitert der Schritt mit dem Hinweis, zuerst den Build auszuführen

#### Scenario: Gescheiterter Build beendet den XCTest-Job
- **GIVEN** der Job „iOS Simulator XCTest“ wartet auf den Build desselben Laufs
- **WHEN** der Job „iOS Simulator build“ fehlschlägt oder abgebrochen wird
- **THEN** scheitert der XCTest-Job sofort, ohne bis zum Timeout zu warten

#### Scenario: Signierter Build ohne wiederholte Prüfungen
- **GIVEN** ein Upload nach TestFlight von `main`
- **WHEN** Flutter-Checks, Flutter-Tests, Simulator-Build und XCTest desselben Commits erfolgreich waren
- **THEN** löst der Signier-Job nur die gesperrten Pakete auf, baut, signiert und lädt hoch, ohne Format, Analyse oder Tests erneut auszuführen
- **AND** scheitert einer dieser Jobs, startet der Signier-Job nicht

## MODIFIED Requirements

### Requirement: Xcode-Version für App Store Connect

Simulator-Build, signierter Build und TestFlight-Upload MUST mit einer festgelegten Xcode-Version laufen, deren iOS-SDK App Store Connect für Uploads verlangt; derzeit Xcode 27.1 mit iOS-27-SDK auf dem GitHub-Runner `xcode-27`. Alle macOS-Jobs MUST dasselbe Runner-Image nutzen.

#### Scenario: Pull Request baut mit iOS-27-SDK
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Job „iOS Simulator build“ läuft
- **THEN** wählt er die in `toolchain.json` festgelegte Xcode-Version 27.1 auf dem Runner `xcode-27` und listet das SDK `iphoneos27.1`

#### Scenario: Festgelegtes Xcode fehlt
- **GIVEN** das Runner-Image enthält die festgelegte Xcode-Version nicht
- **WHEN** ein macOS-Job Xcode auswählt
- **THEN** bricht der Job mit einem Fehler ab, statt mit einer anderen Xcode-Version zu bauen

#### Scenario: TestFlight-Upload ohne SDK-Warnung
- **GIVEN** ein manueller TestFlight-Lauf von `main`
- **WHEN** der Build hochgeladen wird
- **THEN** ist er mit dem iOS-27-SDK gebaut und App Store Connect meldet kein ITMS-90725
