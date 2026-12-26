# Tasks

## 1. Hinweis erkennen

- [x] 1.1 Fixture `notice_limit_reached_pr1242.md` anlegen und `tests/skills/test_pr_wait.py` um Hinweis, anderes Datum und Gegenfälle ergänzen. Prüfung: Ohne die Änderung am Skript scheitern zwei Teiltests in `test_usage_notices_without_a_review_are_info_and_ready`.
- [x] 1.2 `scripts/pr_wait.py`: Eintrag `monthly review limit reached, no review` in `NO_REVIEW_NOTICES` aufnehmen. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` ist grün.

## 2. Abschluss

- [x] 2.1 Skill-Tests, `scripts/lint.sh` und `tools/openspec/openspec.sh validate recognize-gitar-limit-reached --strict` melden keinen Befund aus dieser Änderung.
