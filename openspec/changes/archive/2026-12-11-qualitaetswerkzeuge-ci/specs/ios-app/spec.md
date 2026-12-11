## MODIFIED Requirements

### Requirement: Prüfung und Auslieferung

Ein Pull Request mit App-Änderung MUST Format, Analyse und Flutter-Tests auf Linux bestehen (Europe/Berlin, mit Goldens), bei nativer Änderung auch Simulator-Build und XCTests auf macOS, mit festgelegter Flutter- und Xcode-Version; Screenshots sind ausgesetzt. Signierter Build und TestFlight-Upload MUST nur manuell oder durch die zeitgesteuerte Erneuerung von `main` laufen, jeweils nach Simulator-Build und XCTests; ein Dispatch anderswo MUST sofort fehlschlagen. Swift wird nur in der CI gebaut.

#### Scenario: Pull Request
- **GIVEN** ein Pull Request mit Änderungen nur unter `apps/mobile/lib`
- **WHEN** `ci.yml` den Workflow „Mobile CI“ aufruft
- **THEN** laufen Flutter-Checks und Flutter-Tests auf Linux, aber weder Simulator-Build noch XCTests, kein Signieren und kein Upload

#### Scenario: Pull Request mit nativer Änderung
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile/ios`
- **WHEN** `ci.yml` den Workflow „Mobile CI“ aufruft
- **THEN** laufen zusätzlich Simulator-Build und XCTests auf macOS, aber kein Signieren und kein Upload

#### Scenario: Testaufteilung vollständig
- **GIVEN** die Flutter-Tests laufen auf mehrere Shards verteilt
- **WHEN** eine Testdatei in keinem oder in zwei Shards läge
- **THEN** schlägt jeder Shard-Job fehl, bevor ein Test läuft

#### Scenario: TestFlight von einem Feature-Branch
- **GIVEN** ein Feature-Branch
- **WHEN** jemand den Upload nach TestFlight manuell für diesen Branch anfordert
- **THEN** wird der Signier-Job nicht ausgeführt und es werden keine Signier-Secrets gelesen
- **AND** schlägt ein Prüfjob ohne Secrets sofort mit dem Hinweis fehl, den Lauf von `main` auszulösen, sodass der Lauf rot endet

#### Scenario: Zeitgesteuerte Erneuerung
- **GIVEN** die TestFlight-Erneuerung ruft „Mobile CI“ aus einem `schedule`-Lauf auf `main` mit `upload_testflight` auf
- **WHEN** der Workflow läuft
- **THEN** läuft der Signier-Job mit den bestehenden Main- und Ancestor-Prüfungen und lädt nach TestFlight hoch
- **AND** Läufe aus `push` und `pull_request` signieren und laden weiterhin nicht hoch

### Requirement: Keine doppelten Builds und Prüfungen in der iOS-CI

Der Job „iOS Simulator build“ MUST App, Erweiterungen und Testbundle einmal bauen. Der Job „iOS Simulator XCTest“ MUST erst nach erfolgreichem Build starten, den Simulator auf einem eigenen Runner booten und die gebauten Produkte ohne erneuten Build ausführen. Der signierte Build MUST auf beide Jobs, Flutter-Checks und Flutter-Tests desselben Commits warten und MUST deren Prüfungen nicht wiederholen.

#### Scenario: XCTests ohne zweiten Build
- **GIVEN** der Job „iOS Simulator build“ hat App, Erweiterungen und Testbundle gebaut und hochgeladen
- **WHEN** die XCTests auf dem gebooteten Simulator laufen
- **THEN** nutzen sie die gebauten Produkte mit `test-without-building`
- **AND** fehlt das Testbundle, scheitert der Schritt mit dem Hinweis, zuerst den Build auszuführen

#### Scenario: Gescheiterter Build startet keinen XCTest-Job
- **GIVEN** ein Lauf mit Simulator-Build und XCTests
- **WHEN** der Job „iOS Simulator build“ fehlschlägt oder abgebrochen wird
- **THEN** startet der Job „iOS Simulator XCTest“ nicht und bootet keinen Simulator

#### Scenario: Signierter Build ohne wiederholte Prüfungen
- **GIVEN** ein Upload nach TestFlight von `main`
- **WHEN** Flutter-Checks, Flutter-Tests, Simulator-Build und XCTest desselben Commits erfolgreich waren
- **THEN** löst der Signier-Job nur die gesperrten Pakete auf, baut, signiert und lädt hoch, ohne Format, Analyse oder Tests erneut auszuführen
- **AND** scheitert einer dieser Jobs, startet der Signier-Job nicht

### Requirement: Kein Web-Client

Das Repository SHALL keinen Web-Client mehr enthalten. Die iOS-App MUST der einzige Client der API sein. Build, CI und Deploy MUST ohne Node.js und npm auskommen, ausgenommen der Job `lint` von `ci.yml`, der beides nur für die gepinnte OpenSpec-CLI in `tools/openspec` nutzt.

#### Scenario: CI ohne Node
- **GIVEN** ein Pull Request gegen `main`
- **WHEN** der Workflow „CI“ läuft
- **THEN** richtet außer im Job `lint` kein Schritt Node.js ein und kein anderer Schritt ruft `npm` oder `npx` auf

#### Scenario: Node nur für die Spec-Prüfung
- **GIVEN** ein Pull Request, der `openspec/` ändert
- **WHEN** der Job `lint` von `ci.yml` läuft
- **THEN** richtet er Node.js ein und installiert die CLI aus `tools/openspec`, und keine andere Stufe nutzt npm

#### Scenario: AppHost ohne Web-Ressource
- **GIVEN** der Aspire AppHost im Entwicklungsmodus
- **WHEN** seine Ressourcen aufgelistet werden
- **THEN** gibt es `postgres`, `gainer-db`, `backup-storage`, `backup-blobs` und `api`, aber keine Ressource `web`
