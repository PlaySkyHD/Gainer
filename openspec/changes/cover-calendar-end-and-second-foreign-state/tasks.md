# Tasks

## 1. Regeln

- [x] 1.1 Regel zum Kalenderende in `backend.instructions.md`. Prüfung: `git grep -n '9999-12-31' -- .agents/instructions/backend.instructions.md`, beide Fixture-Fälle in `contracts/fixtures`.
- [x] 1.2 Regel zum zweiten fremden Stand in `sync.instructions.md`. Prüfung: `git grep -n 'zwei fremden Ständen' -- .agents/instructions/sync.instructions.md`, genannte Namen in `apps/mobile/lib`.

## 2. Abschluss

- [x] 2.1 `scripts/lint.sh` und `openspec validate cover-calendar-end-and-second-foreign-state --strict` grün.
