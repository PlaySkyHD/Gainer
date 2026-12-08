# Tasks

## 1. Erkennung in pr_wait

- [x] 1.1 Fixture `tests/skills/fixtures/gitar/approved_notices_pr769.md` aus dem Gitar-Kommentar von PR #769 anlegen und in `tests/skills/test_pr_wait.py` Tests ergänzen: (a) pr769 in der Liste echter Formate → `ready`, Exit 0, `info: comment from gitar-bot[bot] needs no action` (vor dem Fix rot); (b) Varianten (Trial-Zeile mit Zusatzsatz, andere Domain im Link, anderer Hochvolumen-Text, unbekannte Zeile nach `> [!IMPORTANT]`) → `action needed`; (c) Hinweisblöcke mit offenem Review-Befund → `action needed`. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'`.
- [x] 1.2 In `scripts/pr_wait.py` `GITAR_BOILERPLATE` um `> [!NOTE]`, `> [!IMPORTANT]` und `---` ergänzen, `GITAR_NOTICES` mit den zwei Mustern anlegen, in `gitar_reason` per `fullmatch` zulassen und die Docstrings um „usage and trial notices“ ergänzen. Prüfung: Tests aus 1.1 grün.

## 2. Prüfungen

- [x] 2.1 Gesamtprüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, Coverage wie in `sonar-backend.yml`, `python3 scripts/check_skill_layers.py` und `openspec validate pr-wait-gitar-notices --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
