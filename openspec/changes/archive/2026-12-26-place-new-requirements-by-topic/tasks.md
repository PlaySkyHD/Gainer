# Tasks

## 1. Regeln

- [x] 1.1 `implement-issue/SKILL.md`: neue Anforderungen im Archiv-Commit verschieben, samt Ausnahme. Prüfung: `git grep -n 'neue Anforderungen vom Dateiende verschieben' -- .agents/skills/implement-issue/SKILL.md` liefert einen Treffer.
- [x] 1.2 `batch-delivery.md`: dasselbe nach einem lokalen Main-Merge. Prüfung: `git grep -n 'direkt neben einer fremden neuen' -- .agents/skills/batch-delivery.md` liefert einen Treffer.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `openspec validate place-new-requirements-by-topic --strict` ohne neue Befunde. Kein neuer Test: Wortlaut von Skills belegt `git grep` (`testing.instructions.md`).
