# Tasks

## 1. Instruction ändern

- [x] 1.1 Im Abschnitt „MCP-Connector“ von `.agents/instructions/backend.instructions.md` den Fixture-Punkt durch den Text aus #717 ersetzen (Schwelle unter/gleich/über, Rundungsgrenze beiderseits und genau darauf, Präzision, Rundungsmodus, Reihenfolge, Beispiel 400,2 → 400 ohne Hinweis, 400,5 → 401 mit Hinweis). Prüfung: `git diff`, `git grep -n -E 'gemeinsame Fixture|Rundungsgrenze|Rundungsmodus' -- .agents/instructions`.

## 2. Abgleich

- [x] 2.1 Beispielwerte gegen `contracts/fixtures/caffeine-curve.json` prüfen; Mobile- und Code-Review-Instructions sowie die Regel zum Fixture-Build auf Widerspruch prüfen; `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
