# Tasks

## 1. Regel dauerhaft formulieren

- [x] 1.1 In `.agents/skills/code-review/SKILL.md`, Abschnitt „Optionale PR-Bots“, die Befristung streichen und das Verbot ohne zeitliche Bedingung schreiben. Prüfung: `git grep -n -i 'testphase' -- .agents` endet mit Exit 1.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills`, `scripts/lint.sh` und `openspec validate keep-pr-bots-optional --strict` grün.
