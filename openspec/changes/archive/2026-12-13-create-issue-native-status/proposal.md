# Proposal

## Why

`create-issue` verlangt, den nativen Status des neuen Issues zu liefern, nennt aber keinen Weg dorthin. `gh issue create` gibt nur die URL aus; ein Agent las deshalb `gh issue view --json projectItems`, bekam `[]` und meldete „kein Backlog-Status“, obwohl `read_issue.py` für dasselbe Issue `Backlog` zeigte (#960).

## What Changes

- `.agents/skills/create-issue/SKILL.md` liest den nativen Status nach dem Anlegen über `python3 .agents/skills/read-issue/scripts/read_issue.py <n> --repo <owner/repo>` (Feld `status`) und warnt, dass `projectItems` Projekt-Boards zeigt, nicht diesen Status. Bei `null` geht der Übergang an den höheren Aufrufer.
- Frontmatter `direct_scripts` von `create-issue` führt `read_issue.py`; `layers.json` und `docs/skill-graph.html` werden mit `scripts/check_skill_layers.py --write-registry` neu erzeugt.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass create-issue den nativen Status nach dem Anlegen über read_issue.py liest.

## Impact

- Betroffen: `.agents/skills/create-issue/SKILL.md`, `.agents/skills/layers.json`, `docs/skill-graph.html`. Keine APIs, Datenmodelle oder Backend-Komponenten; keine Produktfunktion (Agent-Umgebung, keine Kernjourney).
- Security: keine Auswirkung; `read_issue.py` liest nur.
- Breaking Changes: keine.
- Non-Goals: keine Änderung an `read_issue.py` (#952), an set-issue-status oder an anderen Skills; create-issue setzt den Status weiterhin nicht selbst.
