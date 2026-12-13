# Tasks

## 1. Skript und Tests

- [x] 1.1 Tests in `tests/skills/test_review_brief.py` über `main(argv)`: abgezweigter Branch (Datei von main fehlt in der Dateiliste, „Basis“ und Diff-Befehl nennen die Merge-Base), Basis ist Vorfahr (Basis = übergebene SHA), kein gemeinsamer Vorfahr (Exit 1, stderr, kein Brief); Prüfung: Test „abgezweigter Branch“ ist ohne Skriptänderung rot (`python3 -m unittest tests/skills/test_review_brief.py`)
- [x] 1.2 `review_brief.py`: in `main` nach `resolve_commit` die Basis durch `git merge-base <base-sha> <head-sha>` ersetzen, Docstring ergänzen; Prüfung: `python3 -m unittest tests/skills/test_review_brief.py` grün

## 2. Skill-Text

- [x] 2.1 `.agents/skills/code-review/SKILL.md` Schritt 4: nach dem Aufruf „Das Skript nimmt als Basis die Merge-Base von `<basis>` und `<head>`.“; Prüfung: `git grep -n 'Merge-Base von' -- .agents/skills/code-review/SKILL.md` hat einen Treffer, `python3 scripts/check_skill_layers.py` grün

## 3. Prüfungen

- [x] 3.1 `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` mit `COVERAGE_FILE` im Temp-Verzeichnis grün, neue Zeilen in `review_brief.py` abgedeckt, `coverage report` über `fail_under`
- [x] 3.2 `scripts/lint.sh` grün; `tools/openspec/node_modules/.bin/openspec validate review-brief-merge-base --strict` grün
