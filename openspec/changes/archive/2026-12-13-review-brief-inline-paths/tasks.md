# Tasks

## 1. Skript und Tests

- [x] 1.1 Tests in `tests/skills/test_review_brief.py` neben `test_frontmatter_paths_with_and_without_quotes`: Inline-Liste ergibt dieselben Globs wie die Block-Liste, `paths: foo` ergibt `BriefError`, `main(argv)` endet bei einer solchen Instruction mit Exit 1 und Dateinamen auf stderr; Prüfung: Inline-Test ist ohne Skriptänderung rot (`python3 -m unittest tests/skills/test_review_brief.py`)
- [x] 1.2 Test über alle echten `.agents/instructions/*.instructions.md`: `frontmatter_paths` liefert eine nicht leere Liste oder `None`; jede außer `code-review.instructions.md` hat `.claude/rules/<name>.md` als relativen Symlink auf `../../.agents/instructions/<name>.instructions.md`; Prüfung: mit temporär umbenanntem Symlink rot, sonst grün
- [x] 1.3 `review_brief.py`: `frontmatter_paths` liest die Inline-Liste und wirft bei anderem Wert `BriefError`, `required_instructions` ergänzt den Dateinamen; Prüfung: `python3 -m unittest tests/skills/test_review_brief.py` grün, das `python3 -c`-Beispiel aus #919 gibt `['**/*.sh']` aus

## 2. Prüfungen

- [x] 2.1 `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` mit `COVERAGE_FILE` im Temp-Verzeichnis grün, neue Zeilen in `review_brief.py` abgedeckt, `coverage report` über `fail_under`
- [x] 2.2 `scripts/lint.sh` grün; `tools/openspec/node_modules/.bin/openspec validate review-brief-inline-paths --strict` grün
