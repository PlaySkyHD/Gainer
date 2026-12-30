# Proposal

## Why

Drei Retro-Befunde (#1344, darin enthalten #1352 und #1354) betreffen dieselbe Capability:

- `openspec archive` hängt neue Anforderungen ans Dateiende. `implement-issue` verlangt, sie nach oben zu verschieben, nennt aber kein Werkzeug; bei #1335 (PR #1343) entstand dafür ein Wegwerf-Skript.
- Bei #1349 (PR #1350) fanden zwei Review-Runden Fehler, die keine Regel nennt: Der Merge mischte die Grenzen zweier Wiederholungsziele, und eine offene Ansicht folgte gezogenen Daten nach abgebrochenem Pull nicht.
- Die PRs #1342 und #1346 hielten an, ohne dass Rundenzahl, Befunde, offene Frage und ein fertiger Fix am PR zu sehen waren.

## What Changes

- Neues `scripts/move_spec_requirement.py` verschiebt eine Anforderung samt Szenarien hinter eine genannte andere derselben Hauptspec. `implement-issue` und `batch-delivery.md` nennen den Aufruf.
- `sync.instructions.md`: Objekte, deren Werte nur zusammen gelten, kommen in `_opaqueKeys`.
- `mobile.instructions.md`: Offene Ansichten erfahren gezogene Daten über `sync.onServerStateApplied`.
- `pr-delivery` hält den Stand einer angehaltenen Lieferung als PR-Kommentar fest, `read-pull-request` nennt den letzten Kommentar eines berechtigten Autors.

Non-Goals: Zielanforderung automatisch wählen; `openspec archive` ändern oder umhüllen; Laufdatensatz ins Repository oder in den PR-Body schreiben; App- oder Servercode ändern. Keine Breaking Changes. Security: Das Skript schreibt nur unter `openspec/specs`. Der PR-Kommentar nennt Sicherheitsbefunde ohne Details; fremde Kommentare im öffentlichen Repository zählen nicht. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: vier neue Anforderungen. „Neue Anforderungen stehen nicht am Ende der Hauptspec“ bleibt unverändert.

## Impact

- `scripts/move_spec_requirement.py`, `tests/skills/test_move_spec_requirement.py`
- `.agents/skills/implement-issue/SKILL.md`, `.agents/skills/batch-delivery.md`
- `.agents/skills/pr-delivery/SKILL.md`, `.agents/skills/read-pull-request/SKILL.md`
- `.agents/instructions/sync.instructions.md`, `.agents/instructions/mobile.instructions.md`
- `.agents/skills/layers.json`, `docs/skill-graph.html` (generiert)
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
