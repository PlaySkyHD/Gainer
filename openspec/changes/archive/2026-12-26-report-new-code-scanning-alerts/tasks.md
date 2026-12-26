# Tasks

## 1. Neue Alerts melden

- [x] 1.1 `tests/skills/test_pr_wait.py` um gescheiterte Code-Scanning-Checks mit und ohne neue Alerts, beide Reihenfolgen der Abschnitte, fremden Text und eine fremde App ergänzen. Prüfung: Ohne die Änderung am Skript scheitert `test_a_failed_code_scanning_check_names_new_alerts_behind_a_missing_configuration`.
- [x] 1.2 `scripts/pr_wait.py`: `failure_text` ergänzen und in `check_lines` verwenden. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` ist grün.

## 2. Regel ergänzen

- [x] 2.1 `.agents/instructions/repository.instructions.md`: Umbenennen und Verschieben als Auslöser nennen. Prüfung: `git grep -n 'Alerts 39 und 45' -- .agents/instructions/repository.instructions.md` liefert genau einen Treffer.

## 3. Abschluss

- [x] 3.1 Skill-Tests, `scripts/lint.sh` und `tools/openspec/openspec.sh validate report-new-code-scanning-alerts --strict` melden keinen Befund aus dieser Änderung.
