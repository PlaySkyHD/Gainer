## ADDED Requirements

### Requirement: Keine doppelten Builds und Prüfungen in der iOS-CI

Der Simulator-Job MUST App, Erweiterungen und Testbundle einmal bauen, und die XCTests MUST diese Produkte ohne erneuten Build ausführen. Der signierte Build MUST auf Flutter-Checks, Flutter-Tests und den Simulator-Job desselben Commits warten und MUST deren Prüfungen nicht wiederholen.

#### Scenario: XCTests ohne zweiten Build
- **GIVEN** der Simulator-Job hat App, Erweiterungen und Testbundle gebaut
- **WHEN** die XCTests auf dem gebooteten Simulator laufen
- **THEN** nutzen sie die gebauten Produkte mit `test-without-building`
- **AND** fehlt das Testbundle, scheitert der Schritt mit dem Hinweis, zuerst den Build auszuführen

#### Scenario: Signierter Build ohne wiederholte Prüfungen
- **GIVEN** ein Upload nach TestFlight von `main`
- **WHEN** Flutter-Checks, Flutter-Tests und der Simulator-Job desselben Commits erfolgreich waren
- **THEN** löst der Signier-Job nur die gesperrten Pakete auf, baut, signiert und lädt hoch, ohne Format, Analyse oder Tests erneut auszuführen
- **AND** scheitert einer dieser Jobs, startet der Signier-Job nicht
