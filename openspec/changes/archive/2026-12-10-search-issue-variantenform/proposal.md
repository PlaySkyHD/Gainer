## Why

Vor der Idee #823 fand die Duplikatsuche mit fünf Varianten aus zwei bis drei Wörtern fast nichts: Vier Varianten lieferten 0 Treffer, die fünfte nur ein fachfremdes Issue. Erst eine zweite Runde mit Einzelwörtern fand die verwandten Issues. GitHub verlangt alle Wörter einer Variante (Kontrolllauf im Issue-Body von #825 mit `gh api`: `GPS` 4, `GPS Distanz` 3, `GPS Strecke Karte` 1 Treffer; Wiederholung im Delivery-Preflight am 2026-12-10 mit `search_issue.py`: `GPS` 10, `GPS Strecke Karte` 3). `search-issue` empfiehlt aber „Natürliche Suchbegriffe/Phrasen“ und sagt nicht, was bei 0 Treffern einer Mehrwort-Variante zu tun ist (#825).

## What Changes

- `.agents/skills/search-issue/SKILL.md`, Beispielbefehl: `--query '<Begriff>' --query '<Synonym>'` statt `--query '<Ursache>' --query '<Synonyme>'`.
- Derselbe Skill, Absatz nach dem Beispielbefehl: Jede Variante besteht aus ein bis zwei Begriffen, Synonyme werden als eigene Varianten übergeben, weil GitHub alle Wörter einer Variante verlangt. `in:title,body` bleibt erlaubt, die Regel zu Repository, Typ, Zustand und Labels bleibt.
- Derselbe Skill, Absatz zu `complete=false`: Eine Variante aus mehreren Wörtern mit 0 Treffern wird mit den einzelnen Begriffen wiederholt.
- Texttest `tests/skills/test_search_issue_variants.py` für die drei Stellen.

Non-Goals: keine Änderung an `search_issue.py`, etwa ein automatisches Zerlegen oder `OR`-Verknüpfen. Der Rate-Limit-Absatz aus #822 und der Absatz zur Ausgabe (#841) bleiben unverändert. `create-idea` und `retro` nennen nur die Zahl der Varianten, nicht ihre Form, und bleiben unverändert. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- agent-workflows: `search-issue` verlangt Suchvarianten aus ein bis zwei Begriffen und das Zerlegen einer Mehrwort-Variante ohne Treffer.

## Impact

Nur `.agents/skills/search-issue/SKILL.md` und ein neuer Texttest unter `tests/skills/`. Die Frontmatter-Metadaten bleiben gleich, `layers.json` und `docs/skill-graph.html` ändern sich nicht.
