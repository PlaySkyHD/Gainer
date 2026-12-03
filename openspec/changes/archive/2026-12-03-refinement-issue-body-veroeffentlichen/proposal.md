## Why

Beim Veröffentlichen refineter Issue-Bodys (#590, #596) baute der Agent jedes Mal von Hand eine Folge aus `gh issue view`, `patch.json`, `gh api -X PATCH` und `diff`. Dabei wurde eine veraltete `patch.json` gesendet, ein eigener Status-Write änderte `updatedAt` und täuschte eine Fremdänderung vor, und ein fehlender abschließender Zeilenumbruch erschien als Abweichung. Schritt 7 in `.agents/skills/refinement/SKILL.md` verlangt Konfliktprüfung und Rücklesen, ein Werkzeug dafür fehlt (`direct_scripts: []`). Issue #597.

## What Changes

- Neues Skript `.agents/skills/refinement/scripts/publish_issue_body.py` über `scripts/github_api.py`: liest den aktuellen Body, vergleicht ihn nach `rstrip()` mit dem Basis-Body, bricht bei Fremdänderung mit Exit 2 und Unified Diff ab, sonst `PATCH repos/<repo>/issues/<n>` und unabhängiges Rücklesen. JSON-Ausgabe mit `repository`, `issue`, `result`, `updatedAtBefore`, `updatedAtAfter`.
- `refinement` deklariert das Skript im Frontmatter `direct_scripts`; `layers.json` und `docs/skill-graph.html` werden regeneriert.
- Schritt 7 in `.agents/skills/refinement/SKILL.md` verweist auf das Skript; `conflict` heißt neu lesen und einarbeiten.
- Offline-Tests `tests/skills/test_publish_issue_body.py` mit gefälschtem Transport.
- Non-Goals: keine Änderung an anderen Skills, keine Label-/Status-Writes, kein Ersatz für `set-issue-status`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum skriptgestützten Veröffentlichen des Issue-Bodys im Refinement.

## Impact

- `.agents/skills/refinement/SKILL.md`, `.agents/skills/refinement/scripts/publish_issue_body.py`, `.agents/skills/layers.json`, `docs/skill-graph.html`, `tests/skills/test_publish_issue_body.py`.
- Keine Produkt-, Security- oder Breaking-Auswirkungen.
