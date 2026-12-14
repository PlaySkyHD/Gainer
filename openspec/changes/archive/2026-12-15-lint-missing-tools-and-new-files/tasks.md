# Tasks

## 1. Test

- [x] 1.1 `tests/skills/test_lint_script.py` anlegen: Temp-Git-Repo mit Kopie von `scripts/lint.sh`, Stub für `scripts/check_skill_layers.py` und Stub-Werkzeugen, die ihre Argumente protokollieren. Fälle: (a) `PATH` ohne Werkzeuge ergibt Exit 2, Installationsbefehl, fehlende Werkzeuge und kein `Failed:`; (b) Ruff und shellcheck erhalten neue, ungestagte Dateien, aber keine ignorierte und keine im Arbeitsbaum gelöschte; (c) ein Stub mit Exit 1 ergibt `Failed: <label>` und Exit 1; (d) Werkzeuge nur in `.venv-lint/bin` werden ohne PATH-Anpassung gefunden. Prüfung: Test vor der Umsetzung rot (a, b, d), danach `python3 -m unittest tests/skills/test_lint_script.py` grün.

## 2. Umsetzung

- [x] 2.1 `scripts/lint.sh`: `.venv-lint/bin` vorn an `PATH`, Vorabprüfung mit `command -v` und Exit 2 samt Installationsbefehl, Dateiauswahl mit getrackten und neuen, nicht ignorierten, existierenden Dateien, Kopfkommentar mit beiden Exit-Codes. Prüfung: Test aus 1.1 grün, `scripts/lint.sh` mit installierter `.venv-lint` grün und ohne Werkzeuge Exit 2.
- [x] 2.2 `.gitignore` um `.venv-lint/` ergänzen. Prüfung: `git check-ignore -v .venv-lint/x` trifft `.gitignore`, `git status --porcelain` zeigt `.venv-lint/` nicht.
- [x] 2.3 `.agents/instructions/agent-config.instructions.md` (Satz zu Exit 2 und Installationsbefehl) und Kommentar in `pyproject.toml` (Pfad `tools/lint/requirements.txt`) korrigieren. Prüfung: `git grep -n 'python-lint' -- pyproject.toml` ohne Treffer.

## 3. Abschluss

- [x] 3.1 `python3 -m unittest discover -s tests/skills` und `tools/openspec/node_modules/.bin/openspec validate lint-missing-tools-and-new-files --strict` grün.
