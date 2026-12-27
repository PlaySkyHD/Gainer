# Proposal

## Why

Das Review zu PR #1309 brauchte eine vierte Runde und eine Nutzerfrage wegen Dateinamen, die es im Repository nicht gibt und an denen die Prüfung laut scheiterte (#1311). Die Review-Regeln erlauben, jede konstruierte Eingabe als Wichtig einzustufen.

## What Changes

- `code-review.instructions.md` stuft einen nachgestellten Fehler unter drei belegten Bedingungen nur als Hinweis ein.
- Review-Brief und Triage in `implement-issue` verweisen auf diese Ausnahme.

Non-Goals: andere Schweregrade, Rundengrenze, Umgang mit Hinweisen. Keine Breaking Changes. Security: Eingaben von Nutzern und fremden Clients sowie stille Fehler behalten ihre Einstufung. Zuordnung: Agent-Workflow, kein Produktverhalten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Einstufung laut scheiternder Eingaben ohne Vorkommen.

## Impact

- `.agents/instructions/code-review.instructions.md`, `.agents/skills/implement-issue/SKILL.md`
- `.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`
