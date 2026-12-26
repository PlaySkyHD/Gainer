# Proposal

## Why

Ändert ein Diff, was eine vorhandene Kennzahl zählt, bleiben Leser unbemerkt, die er nicht anfasst. In PR #1202 (Issue #1189) zählte `BlockStatistics.SetCount` danach auch Sätze auf Zeit; `ShareMonthSnapshots.Lifts` blieb unverändert und brach bei einer reinen Halteübung ab. Neue Werte in `ExerciseType` hätten auf Teilen-Seiten Gewichtsrekorde trotz ausgeschaltetem Körpergewicht gezeigt. Beides fiel erst im Review auf und kostete eine weitere Runde (#1205).

## What Changes

- `backend.instructions.md`, Abschnitt „Code“, verlangt vor dem ersten Review die Prüfung jedes Lesers, auch unveränderter und indirekter, und nennt den Suchbefehl ohne Migrationen.
- Leser, die danach auf eine Liste zugreifen oder auf Teilen-Seiten persönliche Werte ausblenden, bekommen einen Test mit dem neuen Fall.

Non-Goals: Produktcode, Tests, `mobile.instructions.md`, Review- und Refinement-Skills, ein Analyzer oder Architekturtest (ob ein Leser den neuen Fall richtig behandelt, ist eine fachliche Bewertung). Keine Breaking Changes. Security: Die Regel stützt das Ausblenden persönlicher Werte auf Teilen-Seiten; Datenverarbeitung ändert sich nicht. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Leser einer Kennzahl mit geänderter Bedeutung prüfen“.

## Impact

- `.agents/instructions/backend.instructions.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
