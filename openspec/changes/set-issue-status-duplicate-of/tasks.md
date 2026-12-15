# Tasks

## 1. Skript und Tests

- [x] 1.1 `tests/skills/test_set_issue_status.py`: Fälle für Duplicate mit `--duplicate-of` (`closeIssue` mit Issue- und Original-Node-ID, Ergebnis mit `duplicateOf`), ohne Argument und bei geschlossenem Issue (`Blocked`, nur Lesezugriffe), Selbstverweis und `--duplicate-of` bei anderem Ziel (`ValueError` ohne Mutation), unbekanntes Original, abweichendes `duplicateOf` nach dem Schreiben (Verifikation scheitert) sowie der CLI-Weg mit Exit 2. Prüfung: vor 1.2 rot.
- [x] 1.2 `.agents/skills/set-issue-status/scripts/set_issue_status.py`: `--duplicate-of`, Guard, Original-Abfrage, `closeIssue`-Mutation und Verifikation gemäß Design. Prüfung: `python3 -m unittest tests.skills.test_set_issue_status` grün, neue Zeilen mit Coverage ≥ 80 %.

## 2. Doku

- [x] 2.1 `.agents/skills/set-issue-status/SKILL.md`: Aufruf mit `--duplicate-of`, neue Exit-2-Fälle und `closeIssue`-Mutation im Rückfallweg. `.agents/skills/refinement-readiness.md`, Paketprüfung Punkt 6: Schließen über set-issue-status mit `--status Duplicate --duplicate-of <führendes Issue>`. Prüfung: `git grep -n 'duplicate-of'` trifft beide Dateien.

## 3. Abschluss

- [x] 3.1 `scripts/lint.sh`, `python3 scripts/check_skill_layers.py` und `tools/openspec/node_modules/.bin/openspec validate set-issue-status-duplicate-of --strict` grün; Anforderungstext höchstens 500 Zeichen.
