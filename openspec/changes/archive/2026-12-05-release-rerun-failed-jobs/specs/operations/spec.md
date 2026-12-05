## ADDED Requirements

### Requirement: Release nach vorübergehendem Runner-Fehler fortsetzen
Skill `release` und `deploy/RUNBOOK.md` SHALL bei einem Fehler vor `publish` drei Wege nennen: bei diagnostiziertem vorübergehendem Runner- oder Infrastrukturfehler `gh run rerun <run-id> --failed` im selben Run, ohne erneutes Backend-Deploy; nach auf `main` behobener Ursache in Workflow, Skripten oder Konfiguration einen erneuten Dispatch mit denselben Werten; bei Fehler im Code des Release-Commits einen neuen Ziel-Commit mit neuer Zustimmung.

#### Scenario: Simulator-Boot-Timeout nach erfolgreichem Deploy
- **GIVEN** `backend` war im Release-Run erfolgreich, `ios` scheitert am Simulator-Boot-Timeout des Runners
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** startet er `gh run rerun <run-id> --failed`, das Backend wird nicht erneut ausgerollt, und `ios` und die davon abhängigen Jobs bis `publish` laufen im selben Run erneut

#### Scenario: Behobener Workflow- oder Konfigurationsfehler
- **GIVEN** ein Release-Run scheiterte vor `publish` an einem Fehler in Workflow, Release-Skript oder Konfiguration, der danach auf `main` behoben wurde
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** dispatcht er `Release` erneut mit derselben Version und SHA, wie in „Tag und Veröffentlichung erst nach erfolgreicher Auslieferung“ erlaubt

#### Scenario: Fehler im Code des Release-Commits
- **GIVEN** ein Release-Run scheiterte vor `publish` an einem Fehler im App- oder Backend-Code des Ziel-Commits, der danach auf `main` behoben wurde
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** führt er den Skill mit dem neuen Ziel-Commit ab der Ermittlung der Notes erneut aus und holt neue Zustimmung ein, statt mit der alten SHA zu dispatchen
