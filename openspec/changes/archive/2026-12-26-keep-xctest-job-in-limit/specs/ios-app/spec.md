## MODIFIED Requirements

### Requirement: Keine doppelten Builds und Prüfungen in der iOS-CI

Der Job „iOS Simulator build“ MUST App, Erweiterungen und Testbundle einmal bauen. Der Job „iOS Simulator XCTest“ MUST erst nach dessen Erfolg auf einem eigenen Runner starten und die gebauten Produkte ohne erneuten Build ausführen. Der signierte Build MUST auf beide Jobs, Flutter-Checks und Flutter-Tests desselben Commits warten und MUST deren Prüfungen nicht wiederholen.

#### Scenario: XCTests ohne zweiten Build
- **GIVEN** der Job „iOS Simulator build“ hat App, Erweiterungen und Testbundle gebaut und hochgeladen
- **WHEN** die XCTests auf dem gebooteten Simulator laufen
- **THEN** nutzen sie die gebauten Produkte mit `test-without-building`
- **AND** fehlt das Testbundle, scheitert der Schritt mit dem Hinweis, zuerst den Build auszuführen

#### Scenario: Gescheiterter Build beendet den XCTest-Job
- **GIVEN** der Job „iOS Simulator XCTest“ hängt vom Job „iOS Simulator build“ desselben Laufs ab
- **WHEN** der Job „iOS Simulator build“ fehlschlägt oder abgebrochen wird
- **THEN** wird der XCTest-Job übersprungen und belegt keinen macOS-Runner

#### Scenario: Signierter Build ohne wiederholte Prüfungen
- **GIVEN** ein Upload nach TestFlight von `main`
- **WHEN** Flutter-Checks, Flutter-Tests, Simulator-Build und XCTest desselben Commits erfolgreich waren
- **THEN** löst der Signier-Job nur die gesperrten Pakete auf, baut, signiert und lädt hoch, ohne Format, Analyse oder Tests erneut auszuführen
- **AND** scheitert einer dieser Jobs, startet der Signier-Job nicht
