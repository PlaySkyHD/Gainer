# Tasks

## 1. Pfad prüfen

- [x] 1.1 `tests/skills/test_pr_wait.py` um abgelehnte Pfade und einen erlaubten Pfad mit Zeitstempel ergänzen. Prüfung: Ohne die Änderung am Skript scheitert `test_gh_api_rejects_options_and_other_targets_before_running_gh`.
- [x] 1.2 `scripts/pr_wait.py`: `API_PATH` ergänzen und in `gh_api` vor dem Aufruf prüfen. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'` ist grün.
- [x] 1.3 `pr_wait.py`, `ci_test_results.py` und `gitar_unrecognized.py` je einmal lesend gegen GitHub ausführen. Prüfung: Keiner meldet einen abgelehnten Pfad.

## 2. Abschluss

- [x] 2.1 `scripts/lint.sh` und `tools/openspec/openspec.sh validate validate-gh-api-path --strict` melden keinen Befund.
