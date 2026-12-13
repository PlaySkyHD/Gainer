# Proposal

## Why

Im Lauf `refine-retro-20261210` startete der Orchestrator für #814 eine ganze Refinement-Session, obwohl `865ecfcf` (#938/#939) die Zieldatei `.agents/instructions/backend.instructions.md` schon umgebaut hatte; die Session ergab nur `already-done`. Im Lauf `retro-20261213a` traf dieselbe Ursache #927 und #933 über `.github/workflows/ci.yml`. `.agents/skills/batch-delivery.md` prüft vor dem Preflight nur die Skillbasis des Orchestrators, nicht ob seit Anlage eines Issues Commits auf `origin/main` dessen Zieldateien geändert haben (#952). `read_issue.py` liefert zudem kein `createdAt`; `updatedAt` taugt nicht, weil jedes Refinement es verschiebt.

## What Changes

- `.agents/skills/read-issue/scripts/read_issue.py`: zusätzliches Ausgabefeld `createdAt` aus `created_at`; `read-issue/SKILL.md` nennt die Anlagezeit bei den gelieferten Feldern.
- `.agents/skills/batch-delivery.md`: neuer Absatz „Zwischenstand je Issue“ direkt nach dem Readiness-Absatz. Vor Preflight bzw. Session-Start pro Issue die im Issue genannten Repository-Pfade (zu ändernde Dateien und genannte Prüforte wie Workflow-Dateien) mit `git log --oneline --first-parent --since=<createdAt> origin/main -- <pfade>` prüfen, `openspec/specs/` weglassen, Treffer mit Commit und PR als Hinweis auf ein mögliches `already-done` in Preflight und Session-Brief übernehmen. Kein automatisches Schließen oder Überspringen. Gilt auch für Refinement-Sessions pro Issue.
- `tests/skills/test_delivery_helpers.py`: Test prüft `createdAt`.

Non-Goals: keine automatische Pfadextraktion aus dem Issue-Text, kein automatisches Schließen/Überspringen, keine Änderung an refine-issue, deliver-issues oder deliver-retro-issues, keine Nachbearbeitung von #814.

Security-Auswirkungen: keine (nur Agent-Umgebung, liest öffentliche Issue-Metadaten). Breaking Changes: keine; das JSON von `read_issue.py` erhält nur ein Feld mehr.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Zwischenstand der Zieldateien vor dem Issue-Start“.

## Impact

`.agents/skills/batch-delivery.md`, `.agents/skills/read-issue/scripts/read_issue.py`, `.agents/skills/read-issue/SKILL.md`, `tests/skills/test_delivery_helpers.py`.
