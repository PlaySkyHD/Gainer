## MODIFIED Requirements

### Requirement: Statische Analyse für Python, Shell und Workflows
`scripts/lint.sh` SHALL die versionierten und die neuen, nicht ignorierten Python-Dateien mit Ruff, Mypy und complexipy (kognitive Komplexität höchstens 15), die Shell-Skripte ebenso mit shellcheck, die Workflows mit actionlint und zizmor und die Skill-Schichten prüfen, jede Prüfung ausführen und scheitern, wenn eine scheitert. Die Werkzeuge SHALL mit Hashes in `tools/lint/requirements.txt` gepinnt sein; der Job `lint` von `ci.yml` SHALL das Skript ausführen.

#### Scenario: Unformatierte Python-Datei
- **GIVEN** eine geänderte Python-Datei, die `ruff format` umformatieren würde
- **WHEN** der Job `lint` läuft
- **THEN** scheitert er, und die Ausgabe nennt danach auch die Ergebnisse von Mypy, shellcheck, actionlint und zizmor

#### Scenario: Unsichere Workflow-Interpolation
- **GIVEN** ein Workflow-Schritt setzt `${{ github.actor }}` direkt in ein `run`-Skript
- **WHEN** `scripts/lint.sh` läuft
- **THEN** meldet zizmor `template-injection`, und das Skript endet mit Exit 1

#### Scenario: Neue, ungestagte Python-Datei
- **GIVEN** eine neue, noch nicht gestagte Datei `scripts/x.py` mit einem Ruff-Fehler, eine ignorierte Python-Datei und eine im Arbeitsbaum gelöschte, noch getrackte Python-Datei
- **WHEN** `scripts/lint.sh` lokal läuft
- **THEN** prüft Ruff `scripts/x.py`, aber weder die ignorierte noch die gelöschte Datei, und das Skript endet mit `Failed: ruff-check` und Exit 1

## ADDED Requirements

### Requirement: Fehlende Lint-Werkzeuge melden
`scripts/lint.sh` SHALL vor den Prüfungen `.venv-lint/bin` unter der Git-Wurzel vorn an `PATH` stellen, falls vorhanden. Fehlt danach ein Werkzeug, SHALL es ohne Prüfung mit Exit 2 enden, die fehlenden Werkzeuge nennen und den Installationsbefehl `python3 -m venv .venv-lint && .venv-lint/bin/pip install --require-hashes -r tools/lint/requirements.txt` ausgeben. `.venv-lint/` SHALL in `.gitignore` stehen.

#### Scenario: Fehlende Werkzeuge
- **GIVEN** ein `PATH` ohne Ruff, Mypy, complexipy, shellcheck, actionlint und zizmor und keine `.venv-lint`
- **WHEN** `scripts/lint.sh` läuft
- **THEN** endet es mit Exit 2, nennt die fehlenden Werkzeuge und den Installationsbefehl und gibt kein `Failed:` aus

#### Scenario: Vorhandene .venv-lint
- **GIVEN** die Werkzeuge liegen nur in `.venv-lint/bin` unter der Git-Wurzel
- **WHEN** `scripts/lint.sh` ohne Anpassung von `PATH` läuft
- **THEN** findet es alle Werkzeuge und führt die Prüfungen aus, und `git status --porcelain` zeigt `.venv-lint/` nicht
