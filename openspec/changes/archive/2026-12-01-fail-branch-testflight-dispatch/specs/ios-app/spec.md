## MODIFIED Requirements

### Requirement: Prüfung und Auslieferung

Jeder Pull Request MUST in der CI Format, Analyse und Flutter-Tests auf Linux bestehen (Tests in UTC und Europe/Berlin, Goldens in Europe/Berlin) sowie iOS-Simulator-Build und XCTest-Suite auf macOS, jeweils mit festgelegter Flutter- und Xcode-Version. Die Screenshot-Aufnahme ist in der CI ausgesetzt. Signierter Build und TestFlight-Upload MUST nur manuell und nur von `main` laufen; ein Dispatch anderswo MUST sofort fehlschlagen. Swift-Code wird nur in der CI gebaut.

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
