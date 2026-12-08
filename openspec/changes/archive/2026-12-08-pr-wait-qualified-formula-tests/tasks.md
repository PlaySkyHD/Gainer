# Tasks

## 1. Systematischer Test

- [x] 1.1 In `tests/skills/test_pr_wait.py` `GitarCommentTests.test_qualified_clean_formulas_stay_action` ergänzen (4 Formeln × 5 Vortexte, `subTest` je Kombination, `assertNotEqual(AND_NO_ISSUES, body)`, Verdikt `pr_wait.ACTION`) und die fünf Einzelfälle aus `test_open_mixed_unknown_or_foreign_gitar_content_stays_action` entfernen. Prüfung: `python3 -m unittest tests.skills.test_pr_wait` grün; mit temporär entferntem Lookahead `(?=(?-i:N))` in `CLEAN_REVIEW` schlägt der neue Test fehl (Änderung nicht committet).

## 2. Prüfungen

- [x] 2.1 Gesamtprüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `python3 scripts/check_skill_layers.py` und `openspec validate pr-wait-qualified-formula-tests --strict` grün; Anforderungstext unter 500 Zeichen.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
