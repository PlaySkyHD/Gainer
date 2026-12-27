# Tasks

## 1. Regel

- [x] 1.1 `agent-config.instructions.md`: Beispiel für disjunkte Klassen im Eintrag zu S8786/S6019 mit `^` verankern. Prüfung: ``git grep -n -F '(`^\s+(\S.*)`)'`` trifft in der Datei nur diesen Eintrag; ``git grep -n -F '(`\s+(\S.*)`)'`` endet dort mit Exit 1.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `openspec validate anchor-s8786-remedy-regex --strict` ohne Befunde. Kein neuer Test: Wortlaut von Instructions belegt `git grep` (`testing.instructions.md`).
