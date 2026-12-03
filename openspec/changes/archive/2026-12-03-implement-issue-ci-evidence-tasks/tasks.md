# Tasks

## 1. Regel in implement-issue

- [x] 1.1 In `.agents/skills/implement-issue/SKILL.md` Schritt 4 „Swift-Builds werden durch CI belegt.“ durch die Regel für Belege ersetzen, die erst die PR-CI liefert; Prüfung: `git grep -n "Swift-Builds werden durch CI belegt" -- .agents` liefert keinen Treffer und der neue Text widerspricht weder „Jede Task-Checkbox erst bei nachgewiesenem Ergebnis setzen“ noch der Archiv-/Rücknahmeregel oder pr-delivery Schritt 1.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.
- [x] 2.2 `tools/openspec/node_modules/.bin/openspec validate implement-issue-ci-evidence-tasks --strict` ist grün.
