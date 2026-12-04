# Proposal

## Why

Im Batch `retro-batch-20261203T2215Z` liefen #594, #612 und #598 parallel, alle mit Ziel-Capability `agent-workflows`. PR #616 (#598) geriet zweimal in einen Merge-Konflikt in `openspec/specs/agent-workflows/spec.md`, nach den Merges von #614 und #615. Jede Konfliktlösung erzeugte einen neuen Head mit vollem CI-, Sonar- und Review-Zyklus. `openspec archive` hängt neue Anforderungen am Ende der Hauptspec an (OpenSpec 1.14.2, `dist/core/specs-apply.js`: „Append any newly added that were not in original order“). Der Batch-Vertrag `.agents/skills/batch-delivery.md` verlangt für Parallelisierung getrennte Dateibereiche, nennt die Hauptspec der Ziel-Capability aber nicht als gemeinsamen Bereich (Issue #618).

## What Changes

- `.agents/skills/batch-delivery.md`: Der Satz zur Parallelisierung nennt die Hauptspec der Ziel-Capability (`openspec/specs/<capability>/spec.md`) als gemeinsamen Dateibereich, begründet mit dem Anhängen durch `openspec archive`, und verlangt für parallele Issues derselben Capability serielles Mergen oder eingeplantes Nachintegrieren von main mit neuen Belegen am neuen Head.
- `.agents/skills/deliver-issues/SKILL.md`: Die Parallelisierungsregel („disjunkten Dateibereichen“) verweist für den Begriff auf den Batch-Vertrag, statt die Regel zu kopieren.

Non-Goals: keine Änderung an OpenSpec oder dessen Archivverhalten, keine Sperrmechanik im Skript, kein Verbot paralleler Umsetzung.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass die Hauptspec der Ziel-Capability bei paralleler Batch-Delivery als gemeinsamer Dateibereich gilt.

## Impact

- `.agents/skills/batch-delivery.md`
- `.agents/skills/deliver-issues/SKILL.md`
- Keine APIs, Datenmodelle oder Backend-Komponenten; Agent-Werkzeuge außerhalb der privaten Kernjourney.
