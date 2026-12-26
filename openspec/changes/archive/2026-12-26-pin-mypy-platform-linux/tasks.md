# Tasks

## 1. Plattform festlegen

- [x] 1.1 `platform = "linux"` mit Kommentar in `[tool.mypy]`, direkt nach `python_version`. Prüfung: `mypy scripts/testflight_whats_new.py` unter Windows rot vor und grün nach der Änderung, `mypy --platform win32 scripts/testflight_whats_new.py` meldet weiter `fchmod`, `git grep -n -E '^platform = "linux"$' -- pyproject.toml` trifft genau einmal.

## 2. Prüfungen

- [x] 2.1 `scripts/lint.sh` grün unter Windows, `mypy --platform win32 .agents/hooks/graphify_session_start.py` ohne Fehler und `openspec validate pin-mypy-platform-linux --strict` grün. Den CI-Job „Static analysis and Python tests“ prüft der PR.
