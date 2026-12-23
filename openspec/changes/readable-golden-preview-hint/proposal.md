# Proposal

## Why

Vor UI-Entwürfen braucht ein Refinement den heutigen Stand der Bildschirme. Die Referenz-Goldens unter `apps/mobile/test/ui` zeigen nur Blockschrift. `refinement-readiness.md` verlangt Entwürfe nach dem Code bestehender Bildschirme, nennt aber keinen Weg, sie anzusehen. Bei #1149–#1153 baute der Agent deshalb eine eigene Testkopie von `apps/mobile` mit echten Schriften, obwohl `apps/mobile/tool/preview_goldens.sh` genau das leistet (#1154).

## What Changes

- `refinement-readiness.md`, Abschnitt „Designphase im Refinement“, Punkt „Bei UI-Entscheidungen …“: Hinweis auf die lesbare Golden-Vorschau mit Verweis auf `mobile.instructions.md`.

Non-Goals: kein kopierter Befehl, keine Änderung am Vorschau-Skript, an `mobile.instructions.md`, `file-pr` oder `README.md`. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Lesbare Vorschau bestehender Bildschirme im Refinement“. „Beschriftungen bestehender Bildschirme im Entwurf“ bleibt unverändert.

## Impact

- `.agents/skills/refinement-readiness.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
