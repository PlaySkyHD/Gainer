# Tasks

## 1. Erkennung in pr_wait

- [x] 1.1 Fixture `tests/skills/fixtures/gitar/approved_open_findings_pr779.md` aus dem Gitar-Kommentar von PR #779 (issuecomment-7517813872, Zeilenend-Leerzeichen entfernt) anlegen und in `tests/skills/test_pr_wait.py` Tests ergänzen: (a) pr779 in der Liste echter Formate → `ready`, Exit 0, `info: comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`; (b) „No open findings; approved, but …“ mitten im Satz → `action needed`. Vor dem Fix rot. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'`.
- [x] 1.2 In `scripts/pr_wait.py` `CLEAN_REVIEW` um „No open findings; approved.“ ergänzen. Prüfung: Tests aus 1.1 grün.

## 2. Prüfungen

- [x] 2.1 Gesamtprüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `python3 scripts/check_skill_layers.py` und `openspec validate pr-wait-gitar-open-findings-approved --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
