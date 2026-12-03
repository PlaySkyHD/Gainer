## ADDED Requirements

### Requirement: Tasks mit reinem PR-CI-Beleg
`implement-issue` SHALL für Belege, die erst die PR-CI liefert (Swift-Builds, macOS-/XCTest-Läufe, Workflow-Änderungen), keine eigene Task-Checkbox anlegen. Die umsetzende Task SHALL den CI-Job als Prüfung nennen und nach lokaler Umsetzung abgehakt werden, damit der Change vor dem Push archiviert wird. `pr-delivery` SHALL den CI-Beleg am Head prüfen. Erzwingt ein CI-Fehler eine Planungsänderung, SHALL die Rücknahmeregel gelten.

#### Scenario: iOS-Änderung mit macOS-Beleg
- **GIVEN** ein Change ändert Swift-Code oder einen CI-Workflow, dessen Prüfung nur die PR-CI auf macOS liefert
- **WHEN** der Agent Tasks plant und die Umsetzung lokal abschließt
- **THEN** nennt die umsetzende Task den CI-Job als Prüfung, alle Tasks sind abgehakt, der Change ist vor dem ersten Push archiviert und der OpenSpec-Check ist im ersten PR-Lauf grün

#### Scenario: CI-Fehler erzwingt Planungsänderung
- **GIVEN** der genannte CI-Job schlägt am PR-Head fehl und die Korrektur ändert Tasks oder Spec-Deltas
- **WHEN** der Agent den Fehler behebt
- **THEN** nimmt er den Archiv-Commit per `git revert` zurück, ändert den aktiven Change und archiviert ihn vor dem nächsten Review erneut
