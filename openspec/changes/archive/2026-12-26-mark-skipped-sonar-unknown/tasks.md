# Tasks

## 1. Sonar-Stand unterscheiden

- [x] 1.1 `tests/skills/test_pr_wait.py` um übersprungene Sonar-Jobs nach gescheitertem Vorgängerjob, Gegenfälle und den Abgleich mit den Workflows ergänzen. Prüfung: Ohne die Änderung am Skript scheitern `test_a_sonar_job_skipped_after_a_failed_needed_job_is_unknown_not_unexpected` und `test_sonar_needs_match_the_workflows`.
- [x] 1.2 `scripts/pr_wait.py`: `SONAR_NEEDS` und `unexpected_sonar_lines` ergänzen, `sonar_lines` darauf umstellen. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` ist grün.

## 2. Abschluss

- [x] 2.1 Skill-Tests, `scripts/lint.sh` und `tools/openspec/openspec.sh validate mark-skipped-sonar-unknown --strict` melden keinen Befund aus dieser Änderung.
