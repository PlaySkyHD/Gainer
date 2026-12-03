## ADDED Requirements

### Requirement: Archivierung vor dem Review vor dem Push
`implement-issue` SHALL nach dem Implementierungs-Commit den Change mit Sync in die Hauptspecs als eigenen Commit archivieren und `openspec validate --specs --strict` bestehen, bevor das Review vor dem Push läuft. Ändert eine Nacharbeit Proposal, Design, Spec-Deltas oder Tasks, SHALL es den Archiv-Commit per `git revert` zurücknehmen, den Change ändern und vor dem nächsten Review neu archivieren. Reine Codekorrekturen SHALL das Archiv belassen. `pr-delivery` SHALL nur Fehlendes nachholen.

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
