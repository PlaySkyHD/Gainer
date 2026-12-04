## MODIFIED Requirements

### Requirement: Prüfung und Auslieferung

Jeder Pull Request MUST in der CI Format, Analyse und Flutter-Tests auf Linux bestehen (Tests in UTC und Europe/Berlin, Goldens in Europe/Berlin) sowie Simulator-Build und XCTests auf macOS, mit festgelegter Flutter- und Xcode-Version; Screenshots sind in der CI ausgesetzt. Signierter Build und TestFlight-Upload MUST nur manuell oder durch die zeitgesteuerte TestFlight-Erneuerung laufen, jeweils nur von `main`; ein Dispatch anderswo MUST sofort fehlschlagen. Swift wird nur in der CI gebaut.

#### Scenario: Pull Request
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Workflow „Mobile CI“ läuft
- **THEN** laufen Flutter-Checks und Flutter-Tests auf Linux und Simulator-Build und XCTests auf macOS, aber kein Signieren und kein Upload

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
