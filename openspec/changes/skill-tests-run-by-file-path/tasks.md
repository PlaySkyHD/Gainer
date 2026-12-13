# Tasks

## 1. Importe und Mypy-Konfiguration

- [x] 1.1 Rot belegen: `python3 -m unittest tests/skills/test_pr_wait.py` im Repo-Root scheitert mit `ModuleNotFoundError: No module named 'script_module'`
- [x] 1.2 In den 14 Dateien `tests/skills/test_*.py` den Import auf `from tests.skills.script_module import load_script` umstellen; Prüfung: `git grep -n '^from script_module import' -- tests/skills` ohne Treffer, `python3 -m unittest tests/skills/test_pr_wait.py` grün
- [x] 1.3 `mypy_path = "tests/skills"` aus `pyproject.toml` `[tool.mypy]` entfernen; Prüfung: `git grep -n mypy_path -- pyproject.toml` ohne Treffer, gepinntes Mypy 2.4.1 über `git ls-files '*.py'` ohne Fehler

## 2. Prüfungen

- [x] 2.1 Jede der 14 Dateien einzeln per Dateipfad grün (Schleife über `python3 -m unittest tests/skills/<datei>`)
- [x] 2.2 `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` mit `COVERAGE_FILE` im Temp-Verzeichnis grün, `coverage report` über `fail_under`
- [x] 2.3 `scripts/lint.sh` mit gepinnten Werkzeugen aus `tools/lint/requirements.txt` grün (Ruff, Mypy); Job `lint` der PR-CI belegt den Rest
