# Tasks

## 1. Skill-Text

- [x] 1.1 In `.agents/skills/pr-delivery/SKILL.md` Schritt 5 hinter den vier Simulator-Mustern den Job-Timeout im Job „iOS Simulator XCTest“ mit der Bedingung „jeder Schritt bis einschließlich „Run complete native XCTest suite“ erfolgreich“ und der Job-API-Abfrage ergänzen; die Diff-Bedingung mit „Für alle diese Muster gilt“ einleiten. Prüfung: `git grep -n "exceeded the maximum execution time" -- .agents/skills/pr-delivery/SKILL.md openspec/changes/name-simulator-job-timeout` trifft Schritt 5 und den Delta.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest tests/skills/test_ci_budget.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.
- [x] 2.2 `tools/openspec/node_modules/.bin/openspec validate name-simulator-job-timeout --strict` ist grün.

## Workflow follow-up

- Change archivieren (`openspec archive name-simulator-job-timeout -y`) und `openspec validate --specs --strict` ausführen.
