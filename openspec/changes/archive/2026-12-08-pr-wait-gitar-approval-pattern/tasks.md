# Tasks

## 1. Erkennung in pr_wait

- [x] 1.1 Fixture `tests/skills/fixtures/gitar/approved_and_no_issues_pr781.md` aus dem Gitar-Kommentar von PR #781 (issuecomment-7518482488, Zeilenend-Leerzeichen entfernt) anlegen und in `tests/skills/test_pr_wait.py` Tests ergänzen: (a) pr781 in der Liste echter Formate → `ready`, Exit 0, `info: comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`; (b) Schlussformel als eigener Absatz, auch nach einer Zeile ohne Punkt → `ready` wie bisher; „…, but\nno issues were found.“, „…, but\n\nno issues were found.“, „…, but...\n\nno issues found.“ und „…, but e.g. no issues were found.“ → `action needed`; (c) „…, but no issues were found.“ und „…, and no issues were found, but a column drops.“ → `action needed`. Vor dem Fix rot. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'`.
- [x] 1.2 In `scripts/pr_wait.py` `CLEAN_REVIEW` durch die kompilierte, case-insensitive Regex ersetzen und in `review_reason` per `search` gegen `section.text.strip()` prüfen; übrige Bedingungen unverändert. Prüfung: Tests aus 1.1 und alle bestehenden Fälle grün.

## 2. Prüfungen

- [x] 2.1 Gesamtprüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `python3 scripts/check_skill_layers.py` und `openspec validate pr-wait-gitar-approval-pattern --strict` grün; Anforderungstext unter 500 Zeichen.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
