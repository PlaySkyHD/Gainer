# Tasks

## 1. Regel aufnehmen

- [x] 1.1 In `.agents/instructions/backend.instructions.md` den Regelpunkt als letzten Punkt im Abschnitt „Code“ einfügen. Prüfung: `sed -n '/^## Code$/,/^## Tests$/p' .agents/instructions/backend.instructions.md | grep -c -F 'PR #1202: Monats-Link brach'` gibt `1` aus.
- [x] 1.2 Suchbefehl der Regel am Anlassfall belegen. Prüfung: `git grep -n -w SetCount 506e047f -- src ':!*/Migrations/*'` nennt `ShareMonthSnapshots.cs`.

## 2. Prüfungen

- [x] 2.1 `openspec validate check-metric-readers --strict` grün, `mobile.instructions.md` unverändert, `scripts/lint.sh` und Skill-Tests ohne neue Befunde.
