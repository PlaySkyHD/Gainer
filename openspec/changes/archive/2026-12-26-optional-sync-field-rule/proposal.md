# Proposal

## Why

In #1186 bekamen Cardio-Blöcke zwei optionale Felder ohne höheres Mindestprotokoll. Zweimal wurde aus einem fehlenden Feld in einem Stand einer älteren App-Version „leer“ statt „unverändert“ (Fixes `00e0d41b`, `8f4dbaae`). `sync.instructions.md` regelt neue Ressourcen und Protokollsprünge, diesen Fall aber nicht (#1194).

## What Changes

- Die Sync-Instructions verlangen für ein neues optionales Feld einer bestehenden Ressource ohne höheres Mindestprotokoll des Typs, dass ein fehlendes Feld auf dem Server, im Modell, im Codec und im Drei-Wege-Merge „unverändert“ heißt. Jede Stelle nennt ihr Vorbild im Code.
- Je Feld verlangen sie einen Merge-Test mit einem Stand, den das neue Modell ohne das Feld gelesen und wieder geschrieben hat.

Non-Goals: Code, Tests, `applyTo`/`paths` der Instruction, automatische Prüfung (ob „fehlt“ und „leer“ dasselbe bedeuten, ist je Feld eine fachliche Bewertung) und das bestehende Feld `activityAdjustment`. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Neue optionale Felder in den Sync-Instructions“. Bestehende Anforderungen bleiben unverändert.

## Impact

- `.agents/instructions/sync.instructions.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
