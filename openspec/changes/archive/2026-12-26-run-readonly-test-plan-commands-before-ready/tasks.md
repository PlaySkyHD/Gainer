# Tasks

## 1. Regel

- [x] 1.1 `refinement-readiness.md`: Punkt zu den Befehlen des Prüfplans hinter dem Null-Treffer-Punkt einfügen. Prüfung: `git grep -n -F 'nur lesenden Befehl des Prüfplans' -- .agents/skills` trifft genau einmal, direkt hinter dem Null-Treffer-Punkt.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `openspec validate run-readonly-test-plan-commands-before-ready --strict` ohne neue Befunde. Kein neuer Test: Wortlaut von Skills belegt `git grep` (`testing.instructions.md`).
