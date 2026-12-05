## ADDED Requirements

### Requirement: Release nach vorübergehendem Runner-Fehler fortsetzen
Skill `release` und `deploy/RUNBOOK.md` SHALL bei einem Fehler vor `publish` zwei Wege unterscheiden: Bei einem diagnostizierten vorübergehenden Runner- oder Infrastrukturfehler ohne Codeänderung `gh run rerun <run-id> --failed` im selben Run, sodass erfolgreiche Jobs wie das Backend-Deploy ihr Ergebnis behalten. Erst nach einer behobenen Ursache im Code einen erneuten Dispatch mit denselben Werten.

#### Scenario: Simulator-Boot-Timeout nach erfolgreichem Deploy
- **GIVEN** `backend` war im Release-Run erfolgreich, `ios` scheitert am Simulator-Boot-Timeout des Runners
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** startet er `gh run rerun <run-id> --failed`, das Backend wird nicht erneut ausgerollt, und `ios`, `testflight-notes` und `publish` laufen im selben Run erneut

#### Scenario: Behobener Code-Fehler
- **GIVEN** ein Release-Run scheiterte vor `publish` an einem Fehler im Code, der danach auf `main` behoben wurde
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** dispatcht er `Release` erneut mit denselben Werten, wie in „Tag und Veröffentlichung erst nach erfolgreicher Auslieferung“ erlaubt
