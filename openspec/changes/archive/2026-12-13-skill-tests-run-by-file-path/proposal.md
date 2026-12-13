# Proposal

## Why

14 der 28 Dateien `tests/skills/test_*.py` importieren `from script_module import load_script`. Das findet Python nur, wenn `tests/skills` auf `sys.path` liegt, also unter `unittest discover -s tests/skills`. Die naheliegende Form `python3 -m unittest tests/skills/test_pr_wait.py` scheitert mit `ModuleNotFoundError`, obwohl Issues und Specs sie als Akzeptanzkriterium nennen (#956).

## What Changes

- Die 14 Testdateien importieren den Helfer über den Pfad ab Repo-Root: `from tests.skills.script_module import load_script`.
- `pyproject.toml` `[tool.mypy]` verliert `mypy_path = "tests/skills"`; sonst sieht Mypy `script_module.py` unter zwei Modulnamen („Source file found twice“).
- Testinhalte und der CI-Workflow bleiben unverändert.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass jede Skill-Testdatei sowohl per Dateipfad als auch per `discover -s tests/skills` läuft.

## Impact

- Betroffen: 14 Dateien unter `tests/skills/`, `pyproject.toml`. Keine APIs, Datenmodelle oder Backend-Komponenten, keine Produktfunktion (Agent-Umgebung, keine Kernjourney).
- Security: keine Auswirkung. Breaking Changes: keine; die CI-Form `discover -s tests/skills` läuft unverändert.
- Non-Goals: kein `__init__.py`-Paket unter `tests/`, keine Änderung an `.github/workflows/ci.yml` oder an Testlogik.
