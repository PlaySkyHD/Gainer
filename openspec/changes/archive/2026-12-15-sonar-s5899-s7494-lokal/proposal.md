# Proposal

## Why

Sonar meldete `python:S5899` in PR #1056 (`b8ab8fc9`, `tests/skills/test_githooks.py:38`, `GitHookTestCase.copy_wrapper`) und `python:S7494` in PR #1076 (`5ee694d1`, `scripts/check_sonar_python.py:69`, `dict(...)` mit Generator), obwohl drei Review-Runden S5899 als eingehalten bestätigten. Kein lokales Werkzeug prüft die Regeln (#1078, gebündelt #1081). Die Instruction zu S5899 nennt nur direkte Unterklassen von `unittest.TestCase`; Sonar prüft die Erbkette transitiv und verlangt genau eine Basis.

## What Changes

- `scripts/check_sonar_python.py` meldet zusätzlich `python:S5899` und `python:S7494` (nur `dict(...)`; `list`/`set` meldet Ruff C400/C401). `scripts/lint.sh` bleibt unverändert, es ruft das Skript schon für alle Python-Dateien auf.
- `tests/skills/test_check_sonar_python.py`: Befunde und Ausnahmen beider Regeln.
- `tests/skills/test_testflight_refresh.py`: `dict(line.split("=", 1) for line in …)` als Dict-Comprehension.
- `.agents/instructions/agent-config.instructions.md`: Klammer zu `check_sonar_python.py` um S5899/S7494 ergänzen, S5899-Eintrag richtigstellen (genau eine Basis, transitiv).

Non-Goals: neues Skript, Änderung an `scripts/lint.sh`, Typinferenz über Dateigrenzen, Suppressions-Mechanismus, weitere Sonar-Regeln.

Security: keine Auswirkung auf App, API oder Daten. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Lokale Prüfung von Sonar python:S5899 und python:S7494“.

## Impact

`scripts/check_sonar_python.py`, `tests/skills/test_check_sonar_python.py`, `tests/skills/test_testflight_refresh.py`, `.agents/instructions/agent-config.instructions.md`.
