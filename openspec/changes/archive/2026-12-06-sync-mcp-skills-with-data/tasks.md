## 1. Ausgelieferte Skills

- [x] 1.1 `supplement-evidence/SKILL.md`: erfasste Werte korrigieren, Koffein-Fragen auf `get_caffeine` und `get_profile` verweisen; Prüfung: `git grep -n -i "does not log.*caffeine" -- src/Gainer.Api/Mcp/Skills` leer, `ConnectorFlowTests` grün
- [x] 1.2 `supplement-evidence/references/performance.md`: `get_caffeine` im Abschnitt Koffein; Prüfung: `ConnectorFlowTests` grün
- [x] 1.3 `nutrition-energy-macros/references/macros.md`: `localTime` für die Verteilung über den Tag; Prüfung: `git grep -n localTime -- src/Gainer.Api/Mcp/Skills/nutrition-energy-macros`
- [x] 1.4 Eval-Fall `tests/mcp-skill-evals/supplement-evidence/evals/caffeine-pre-workout-and-sleep` mit `get_caffeine`; Prüfung: JSON gültig, Tool-Namen existieren

## 2. Regeln

- [x] 2.1 `refinement-readiness.md` Designpunkt „MCP-Skills“, `refine-issue` meldet fehlenden Nachweis; Prüfung: `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'`
- [x] 2.2 `backend.instructions.md` und `code-review.instructions.md` Prüfregel; Prüfung: wie 2.1

## 3. Prüfen

- [x] 3.1 `openspec validate sync-mcp-skills-with-data --strict`
