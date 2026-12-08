# Tasks

## 1. Regel

- [x] 1.1 In `.agents/instructions/backend.instructions.md`, Abschnitt „MCP-Connector“, im Punkt „Rechnet die App eine Kennzahl selbst …“ nach „Die Fixture dokumentiert Präzision, Rundungsmodus und die Reihenfolge von Rundung und Vergleich.“ den Satz aus #765 einfügen, mit der Zwischenrundung auf Hundertstel wie in der Fixture (101,495 → 101,50 → 102 mg; Review-Befund Runde 1). Prüfung: `git grep -n "ganzen Einheiten der letzten Stelle" -- .agents/instructions/backend.instructions.md` liefert genau einen Treffer in dieser Zeile; sie enthält „#753“ und „#709“.

## 2. Prüfungen

- [x] 2.1 `git grep -n -i "Rundungsgrenze" -- .agents` zeigt keine abweichende Fassung; `mobile.instructions.md` und `code-review.instructions.md` unverändert.
- [x] 2.2 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `openspec validate hundredths-mean-rule --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
