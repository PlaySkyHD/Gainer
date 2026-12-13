# Design

## Context

Unter `discover -s tests/skills` legt unittest `tests/skills` auf `sys.path`; beim Aufruf per Dateipfad importiert es die Datei als `tests.skills.<name>` mit dem Repo-Root auf `sys.path`. Unter `tests/` liegt kein `__init__.py`; Python löst `tests.skills` als Namespace-Paket auf. Mypy läuft mit `explicit_package_bases = true` über alle `git ls-files '*.py'`.

## Goals / Non-Goals

**Goals:** Beide Aufrufformen funktionieren ohne Boilerplate je Datei; Ruff, Mypy und Coverage bleiben grün.

**Non-Goals:** Umbau der Testsuite in ein reguläres Paket.

## Decisions

- Import `from tests.skills.script_module import load_script`. Unter `discover -s tests/skills` liegt der Repo-Root ebenfalls auf `sys.path` (aktuelles Arbeitsverzeichnis), deshalb funktionieren beide Formen. Verworfen: `sys.path.insert` je Datei (Boilerplate in 14 Dateien); nur Doku der discover-Form (behebt die Falle nicht).
- `mypy_path = "tests/skills"` entfernen. Mit dem neuen Import gibt es keinen Top-Level-Import `script_module` mehr; die Zeile ließe Mypy dieselbe Datei unter zwei Modulnamen finden.

## Risks / Trade-offs

- [Discover aus einem anderen Arbeitsverzeichnis als dem Repo-Root findet `tests.skills` nicht] → CI und alle dokumentierten Aufrufe laufen im Repo-Root; die Spec nennt den Repo-Root ausdrücklich.
