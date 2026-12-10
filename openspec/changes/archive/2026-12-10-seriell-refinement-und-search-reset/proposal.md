## Why

Im Lauf `rwr-20261209-training-feedback` legten fünf parallele Forks sieben Ideen an. Vier bekamen bei der Duplikatsuche HTTP 403, weil sich alle das Search-Kontingent von 30 Anfragen pro Minute teilten. Jeder Fork erbte den vollen Kontext von rund 250k Token. Auch die Refinements liefen parallel: Ein Fork entwarf Folge-Issues gegen einen veralteten Stand von #820, und die Paketprüfung hatte keinen Besitzer. Ein anderer Fork bearbeitete zwei Refinements und erreichte das Turn-Limit. `run-with-retro` und `refinement` sagen nicht, wie mehrere Ideen oder Issues eines Auftrags abzuarbeiten sind. `search-issue` verlangt bei Rate-Limit-Fehlern einen Wiederaufnahmepunkt, nennt aber nicht, wie man ihn ermittelt (#822).

## What Changes

- `.agents/skills/run-with-retro/SKILL.md`, Schritt 2: Mehrere Ideen oder Issues eines Auftrags laufen nacheinander. Parallele Unteragenten oder Sessions gibt es nur auf ausdrücklichen Nutzerauftrag, wie in `batch-delivery.md`. Ein Unteragent übernimmt höchstens ein Refinement und gibt dessen Folge-Issues als Queue zurück. Bei einem gemeinsam refineten Paket führt der Auftraggeber die Paketprüfung aus und bestätigt erst danach `ready` und Todo.
- `.agents/skills/refinement/SKILL.md`, Absatz zu Folge-Issues: Die Queue wird nacheinander abgearbeitet. Parallele Unteragenten gibt es nur auf ausdrücklichen Nutzerauftrag.
- `.agents/skills/search-issue/SKILL.md`, letzter Absatz: Den Wiederaufnahmepunkt liefert `gh api rate_limit --jq .resources.search.reset`. Der Aufrufer wartet bis dahin und wiederholt die Suche einmal.
- Texttest `tests/skills/test_serial_work_and_search_reset.py` für die drei Stellen.

Non-Goals: keine Änderung an `search_issue.py` oder `scripts/github_api.py`; keine Regel für Delivery-Batches, die `batch-delivery.md` und `deliver-issues` bereits regeln. Ein ausdrücklicher Nutzerauftrag für parallele Sessions oder Unteragenten bleibt erlaubt, etwa parallele T3-Threads je Issue in einem Delivery-Batch. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- agent-workflows: Mehrere Ideen und Refinements eines Auftrags laufen nacheinander. `search-issue` nennt den Reset-Zeitpunkt des Search-Kontingents als Wiederaufnahmepunkt.

## Impact

Nur Skill-Texte unter `.agents/skills/` und ein Texttest unter `tests/skills/`. `search-issue/SKILL.md` ändern danach auch #825 und #841 in anderen Absätzen.
