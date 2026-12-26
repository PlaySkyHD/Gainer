# Proposal

## Why

#1192 hob das Mindestprotokoll des bestehenden Typs `TrainingSchedule` von 11 auf 23. Anforderungen in den Hauptspecs mit der alten Nummer blieben stehen, das Review fand den Widerspruch erst spät. `sync.instructions.md` regelt Konstanten im Code und neue Anforderungen, aber nicht bestehende Anforderungen zum selben Typ (#1215).

## What Changes

- Die Sync-Instructions verlangen bei höherem Mindestprotokoll eines bestehenden Typs vor dem Archivieren eine Suche in den Hauptspecs nach dessen bisheriger Nummer und Konstante und nennen den Befehl.
- Jede Anforderung, die diese Angabe für den Typ trägt, kommt als MODIFIED in den Delta, bei einer Nummer im Titel zusätzlich als RENAMED. Angaben zu anderen Typen bleiben.

Non-Goals: die veralteten Angaben in `ai-connector` und `offline-sync` selbst (Rhythmus: #1212) und ein CI-Check (ob ein Treffer den Typ meint, ist eine fachliche Bewertung). Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Bisheriges Mindestprotokoll in den Hauptspecs“. Bestehende Anforderungen bleiben unverändert.

## Impact

- `.agents/instructions/sync.instructions.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
