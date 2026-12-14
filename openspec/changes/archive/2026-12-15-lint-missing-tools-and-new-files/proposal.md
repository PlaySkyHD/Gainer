# Proposal

## Why

`scripts/lint.sh` meldet fehlende Werkzeuge in einem frischen Worktree als Befund (`Failed: …`, Exit 1), ohne den Installationsbefehl zu nennen. Belegt in den Deliveries #952, #949, #933, #877 und #902. Die empfohlene `.venv-lint` ist zudem nicht ignoriert. Außerdem prüft das Skript nur Dateien im Index, sodass neue, noch nicht gestagte Python- und Shell-Dateien lokal still durchrutschen (#990, belegt in #916 und #902).

## What Changes

- `scripts/lint.sh` stellt `.venv-lint/bin` unter der Git-Wurzel vorn an `PATH`, falls vorhanden.
- Fehlt danach eines der Werkzeuge `ruff`, `mypy`, `complexipy`, `shellcheck`, `actionlint` oder `zizmor`, endet das Skript vor den Prüfungen mit Exit 2, nennt die fehlenden Werkzeuge und den Installationsbefehl. Exit 1 bleibt „Befund“.
- Die Dateiauswahl umfasst getrackte und neue, nicht ignorierte Dateien; im Arbeitsbaum gelöschte Pfade fallen weg.
- `.gitignore` ignoriert `.venv-lint/`.
- `agent-config.instructions.md` nennt das Verhalten bei fehlenden Werkzeugen; der Kommentar in `pyproject.toml` nennt den richtigen Pfad `tools/lint/requirements.txt`.
- Neuer Test `tests/skills/test_lint_script.py`.

Non-Goals: automatisches Installieren durch `lint.sh` (ein Lint-Lauf lädt nichts aus dem Netz), eine venv außerhalb der Git-Wurzel, Änderungen am CI-Job `lint`, die Sonar-Liste in `agent-config.instructions.md`.

Security: keine Auswirkung auf App, API oder Daten. Der Lauf bleibt offline. Breaking Changes: keine; nur der Exit-Code bei fehlenden Werkzeugen ändert sich von 1 auf 2.

Einordnung: Entwicklungswerkzeug, keine Produktfunktion; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: „Statische Analyse für Python, Shell und Workflows“ prüft auch neue, nicht ignorierte Dateien; neue Anforderung „Fehlende Lint-Werkzeuge melden“.

## Impact

`scripts/lint.sh`, `.gitignore`, `.agents/instructions/agent-config.instructions.md`, `pyproject.toml` (Kommentar), `tests/skills/test_lint_script.py`. CI-Job `lint` unverändert; dort ist alles getrackt und die Werkzeuge liegen im `PATH`.
