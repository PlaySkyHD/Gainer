## MODIFIED Requirements

### Requirement: Prüfung und Auslieferung

Jeder Pull Request MUST in der CI Format, Analyse und Flutter-Tests mit festgelegter Flutter-Version auf Linux bestehen, die Tests in UTC und in Europe/Berlin, die Goldens in Europe/Berlin. Er MUST außerdem einen iOS-Simulator-Build, die XCTest-Suite und die Screenshot-Aufnahmen auf macOS mit festgelegter Xcode- und Flutter-Version bestehen. Ein signierter Build und der TestFlight-Upload MUST nur manuell und nur von `main` ausgelöst werden können. Swift-Code wird nur in der CI gebaut.

#### Scenario: Pull Request
- **GIVEN** ein Pull Request mit Änderungen unter `apps/mobile`
- **WHEN** der Workflow „Mobile CI“ läuft
- **THEN** laufen Flutter-Checks und Flutter-Tests auf Linux und Simulator-Build, XCTests und Screenshot-Aufnahme auf macOS, aber kein Signieren und kein Upload

#### Scenario: Testaufteilung vollständig
- **GIVEN** die Flutter-Tests laufen auf mehrere Shards verteilt
- **WHEN** eine Testdatei in keinem oder in zwei Shards läge
- **THEN** schlägt jeder Shard-Job fehl, bevor ein Test läuft

#### Scenario: TestFlight von einem Feature-Branch
- **GIVEN** ein Feature-Branch
- **WHEN** jemand den Upload nach TestFlight manuell für diesen Branch anfordert
- **THEN** wird der Signier-Job nicht ausgeführt und es werden keine Signier-Secrets gelesen
