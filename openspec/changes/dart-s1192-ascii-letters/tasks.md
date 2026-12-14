# Tasks

## 1. Mobile-Instruction

- [x] 1.1 In `.agents/instructions/mobile.instructions.md` im S1192-Teil „Literale nur aus Buchstaben, Ziffern, `_` und `-`“ durch „Literale nur aus ASCII-Buchstaben, Ziffern, `_` und `-`“ ersetzen; Prüfung: `git grep -n 'nur aus ASCII-Buchstaben' -- .agents/instructions/mobile.instructions.md` trifft den S1192-Teil, `git grep -n 'nur aus Buchstaben, Ziffern' -- .agents/instructions` trifft nichts.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate dart-s1192-ascii-letters --strict` und `git diff --check` sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive dart-s1192-ascii-letters -y`, danach `openspec validate --specs --strict`.
