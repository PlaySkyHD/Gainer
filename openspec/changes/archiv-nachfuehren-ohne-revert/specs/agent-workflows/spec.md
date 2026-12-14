# Spec Delta

## MODIFIED Requirements

### Requirement: Archivierung vor dem Review vor dem Push
`implement-issue` SHALL nach dem Implementierungs-Commit den Change mit Sync in die Hauptspecs als eigenen Commit archivieren und `openspec validate --specs --strict` bestehen, bevor das Review vor dem Push läuft. Ändert eine Nacharbeit Spec-Deltas, SHALL es den Archiv-Commit per `git revert` zurücknehmen, den Change ändern und vor dem nächsten Review neu archivieren. Reine Codekorrekturen SHALL das Archiv belassen. `pr-delivery` SHALL nur Fehlendes nachholen.

#### Scenario: Review vor dem Push
- **GIVEN** ein Agent hat einen Change über `implement-issue` vollständig umgesetzt
- **WHEN** er das Review vor dem Push über `code-review` startet
- **THEN** liegt der Change bereits unter `openspec/changes/archive/`, die Hauptspecs sind synchronisiert und strikt validiert, und der Reviewer meldet keine fehlende Archivierung

#### Scenario: Befund betrifft die Spec
- **GIVEN** ein Review verlangt eine Änderung an einer Anforderung des bereits archivierten Changes
- **WHEN** der Agent den Befund behebt
- **THEN** nimmt er Archivierung und Sync per `git revert` des Archiv-Commits zurück, ändert den aktiven Change und archiviert ihn vor dem nächsten Review erneut

#### Scenario: Reine Codekorrektur
- **GIVEN** ein Review-Befund betrifft nur Code innerhalb bestehender Tasks
- **WHEN** der Agent ihn behebt
- **THEN** bleiben archivierter Change und Hauptspecs unverändert

### Requirement: Tasks mit reinem PR-CI-Beleg
`implement-issue` SHALL für Belege, die erst die PR-CI liefert (Swift-Builds, macOS-/XCTest-Läufe, Workflow-Änderungen), keine eigene Task-Checkbox anlegen. Die umsetzende Task SHALL den CI-Job als Prüfung nennen und nach lokaler Umsetzung abgehakt werden, damit der Change vor dem Push archiviert wird. `pr-delivery` SHALL den CI-Beleg am Head prüfen. Erzwingt ein CI-Fehler eine Planungsänderung, SHALL die Rücknahmeregel gelten.

#### Scenario: iOS-Änderung mit macOS-Beleg
- **GIVEN** ein Change ändert Swift-Code oder einen CI-Workflow, dessen Prüfung nur die PR-CI auf macOS liefert
- **WHEN** der Agent Tasks plant und die Umsetzung lokal abschließt
- **THEN** nennt die umsetzende Task den CI-Job als Prüfung, alle Tasks sind abgehakt, der Change ist vor dem ersten Push archiviert und der OpenSpec-Check ist im ersten PR-Lauf grün

#### Scenario: CI-Fehler erzwingt Planungsänderung
- **GIVEN** der genannte CI-Job schlägt am PR-Head fehl und die Korrektur ändert Spec-Deltas
- **WHEN** der Agent den Fehler behebt
- **THEN** nimmt er den Archiv-Commit per `git revert` zurück, ändert den aktiven Change und archiviert ihn vor dem nächsten Review erneut

#### Scenario: CI-Fehler ändert nur Tasks
- **GIVEN** der genannte CI-Job schlägt am PR-Head fehl und die Korrektur ändert nur Tasks
- **WHEN** der Agent den Fehler behebt
- **THEN** führt er `tasks.md` im Archivordner in einem Commit `docs(openspec): <change> nachführen` nach, ohne Revert und ohne Änderung der Hauptspecs

## ADDED Requirements

### Requirement: Nachführen von Proposal, Design und Tasks im Archiv
Betrifft eine Nacharbeit nur Proposal, Design oder Tasks eines archivierten Changes, SHALL `implement-issue` diese Dateien im Archivordner ändern und als eigenen Commit `docs(openspec): <change> nachführen` festhalten, ohne Revert und Hauptspec-Änderung. Neue Tasks SHALL nur abgehakt nach belegtem Ergebnis hinzukommen. Ein späterer Archiv-Revert SHALL zuerst die Nachführ-Commits rückwärts zurücknehmen und ihren Inhalt im aktiven Change neu anwenden. Der Revert-Weg SHALL erlaubt bleiben.

#### Scenario: Befund betrifft nur das Design
- **GIVEN** ein Review verlangt nur eine Ergänzung in `design.md` des archivierten Changes
- **WHEN** der Agent den Befund behebt
- **THEN** ändert er `openspec/changes/archive/<datum>-<name>/design.md` in einem Commit `docs(openspec): <change> nachführen`, und Archiv-Commit sowie `openspec/specs/` bleiben unverändert

#### Scenario: Befund betrifft Design und Spec
- **GIVEN** ein Befund verlangt Änderungen an `design.md` und an einem Spec-Delta
- **WHEN** der Agent ihn behebt
- **THEN** nimmt er den Archiv-Commit per `git revert` zurück, ändert beides im aktiven Change und archiviert neu, ohne zusätzlichen Nachführ-Commit

#### Scenario: Spec-Befund nach einem Nachführ-Commit
- **GIVEN** der PR enthält nach dem Archiv-Commit bereits einen Commit `docs(openspec): <change> nachführen`, und ein späterer Befund verlangt eine Änderung an einem Spec-Delta
- **WHEN** der Agent den Archiv-Commit zurücknimmt
- **THEN** nimmt er zuerst die Nachführ-Commits in umgekehrter Reihenfolge per `git revert` zurück, danach den Archiv-Commit, wendet ihre Änderungen im aktiven Change erneut an und archiviert neu, ohne modify/delete-Konflikt
