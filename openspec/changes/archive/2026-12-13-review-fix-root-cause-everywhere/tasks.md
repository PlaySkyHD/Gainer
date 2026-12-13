# Tasks

## 1. Brief und Test

- [x] 1.1 Test in `tests/skills/test_review_brief.py`: Abschnitt „Berichtsformat“ eines erzeugten Briefs enthält „übrigen Stellen derselben Ursache“ und „zählen als ein Befund“; Prüfung: ohne Skriptänderung rot, danach `python3 -m unittest tests/skills/test_review_brief.py` grün
- [x] 1.2 `review_brief.py` (`report_section`): Befundzeile um die übrigen Stellen derselben Ursache als einen Befund ergänzen; Prüfung: Test aus 1.1 grün

## 2. Regeltexte

- [x] 2.1 `code-review/SKILL.md`: Absatz „Liefere …“ und Suchregel des Aufrufers vor jedem Fix; `code-review.instructions.md`, Abschnitt „Ausgabe“; Prüfung: `git grep -n "übrigen Stellen derselben Ursache" -- .agents` trifft Instructions, Skill und Skript, `python3 scripts/check_skill_layers.py` grün

## 3. Prüfungen

- [x] 3.1 `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` mit `COVERAGE_FILE` im Temp-Verzeichnis grün, `coverage report` über `fail_under`
- [x] 3.2 `scripts/lint.sh` grün; `tools/openspec/node_modules/.bin/openspec validate review-fix-root-cause-everywhere --strict` grün
