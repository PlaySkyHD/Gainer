## Why

Im Refinement-Lauf `rwr-20261209-training-feedback` (#818) las ein Agent die Ausgabe von `search_issue.py` unter `items` und `results`. Das Skript liefert die Treffer aber unter `issues`. Alle fünf Duplikatsuchen zeigten deshalb 0 Treffer bei `complete=true` und liefen erneut, mit 5 zusätzlichen Anfragen aus dem gemeinsamen Search-Kontingent von 30 Anfragen pro Minute (#822). `search-issue/SKILL.md` nennt nur die Inhalte der Ausgabe, nicht ihre Form; die steht nur im Skript (#841).

## What Changes

- `.agents/skills/search-issue/SKILL.md`, Absatz „Problem, Ursache, betroffene Komponente …“: nach dem Satz „Liefere vollständige Titel/Body, …“ die Form der JSON-Ausgabe nennen: `complete`, je Variante `searches[]` mit `query`, `total`, `fetched` und `complete`, die Kandidaten unter `issues[]` (nicht `items`) mit `number`, `url`, `title`, `state`, `labels`, `updatedAt`, `matchedQueries` und vollem `body`. Dazu: zum Sichten zuerst nur `number`, `state` und `title` ausgeben.
- `tests/skills/test_search_issue.py`: Test, dass die im Skill genannten Schlüssel in der tatsächlichen Ausgabe von `search()` vorkommen und die Einträge unter `searches` und `issues` vollständig beschreiben.

Non-Goals: keine Änderung an `search_issue.py` und an seiner Ausgabe. Die übrigen Absätze des Skills (#822, #825) bleiben unverändert. `create-idea` und `retro` beschreiben die Ausgabe nicht und bleiben unverändert. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- agent-workflows: `search-issue` nennt die Form seiner JSON-Ausgabe passend zum Skript.

## Impact

Nur `.agents/skills/search-issue/SKILL.md` und `tests/skills/test_search_issue.py`. Die Frontmatter-Metadaten bleiben gleich, `layers.json` und `docs/skill-graph.html` ändern sich nicht.
