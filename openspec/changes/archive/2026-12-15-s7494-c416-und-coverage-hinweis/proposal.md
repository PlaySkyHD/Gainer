# Proposal

## Why

In PR #1089 schlugen Codex und Gitar für `tests/skills/test_testflight_refresh.py` die Form `{k: v for k, v in …}` vor. Ruff 0.17.7 meldet sie als C416 und schlägt `dict(...)` vor, was wieder Sonar `python:S7494` auslöst. Der S7494-Hinweis in `.agents/instructions/agent-config.instructions.md` nennt diese Falle nicht (#1090). Außerdem nennt der Punkt „Sonar-Gate“ nicht, woher `coverage` für die lokale Messung kommt; im System-Python fehlt es, gepinnt ist es in `tools/lint/requirements.txt` (#1091, gebündelt in #1090).

## What Changes

- S7494-Eintrag: Die Dict-Comprehension muss Schlüssel oder Wert umformen; `{k: v for k, v in …}` meldet Ruff C416 und führt zurück zu `dict(...)`. Abhilfe für `key=value`-Zeilen mit `line.partition("=")`, Vorbild `tests/skills/test_testflight_refresh.py`.
- Punkt „Sonar-Gate“: `coverage` pinnt `tools/lint/requirements.txt`; nach der Installation für `scripts/lint.sh` liegt es unter `.venv-lint/bin/coverage`, keine eigene venv.

Non-Goals: keine Änderung an `scripts/check_sonar_python.py`, `scripts/lint.sh`, `.github/workflows/ci.yml` oder der Ruff-Konfiguration.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Produktjourneys betroffen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „S7494-Hinweis nennt Ruff C416“ und „Gepinntes coverage für die lokale Messung“.

## Impact

Betroffen ist nur `.agents/instructions/agent-config.instructions.md`.
