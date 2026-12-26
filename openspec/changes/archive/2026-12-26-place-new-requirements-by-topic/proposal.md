# Proposal

## Why

`openspec archive` hängt neue Anforderungen ans Ende der Hauptspec. Liefern mehrere PRs Anforderungen derselben Capability, meldet GitHub nach jedem fremden Merge einen Konflikt; jeder kostet einen Main-Merge, einen CI-Lauf und eine Review-Runde (PRs #1236, #1241, #1244). Weder `implement-issue` noch `batch-delivery.md` regeln den Platz der neuen Anforderung (#1248).

## What Changes

- `implement-issue` verschiebt neue Anforderungen schon im Archiv-Commit unverändert vom Dateiende hinter eine thematisch verwandte weiter oben.
- `batch-delivery.md` verlangt dasselbe nach einem lokalen Main-Merge, wenn die eigene Anforderung am Dateiende oder direkt neben einer fremden neuen steht.
- Hatte die Hauptspec vorher höchstens eine Anforderung, entfällt das Verschieben.

Non-Goals: kein Skript zum Verschieben, keine Änderung an `.gitattributes`, an der OpenSpec-CLI oder an der Regel zum Archiv-Revert. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Neue Anforderungen stehen nicht am Ende der Hauptspec“. Bestehende Anforderungen bleiben unverändert.

## Impact

- `.agents/skills/implement-issue/SKILL.md`
- `.agents/skills/batch-delivery.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
