# Proposal

## Why

Kein lokales Werkzeug prüft Sonar `python:S5778` (mehrere möglicherweise werfende Aufrufe in einem `assertRaises`-Block) und `python:S3358` (verschachtelte bedingte Ausdrücke). Die Prosaregel in `agent-config.instructions.md` hat S5778 nicht verhindert: `tests/skills/test_set_issue_status.py` traf es zweimal (#521 an `899479a`, PR #1054 an `6c1832f6`), S3358 traf `review_brief.py:445` an `61d60758` (PR #1052). Erst Review-Runden fanden die Befunde. Außerdem meldet Ruff `SIM114` Sonar `python:S1871` nur für benachbarte gleiche Zweige; die Instruction führt S1871 nicht mehr (#1042). Gebündelt: #1055, #1053, #1042.

## What Changes

- Neu `scripts/check_sonar_python.py`: meldet S5778 mit den Ausnahmen aus SonarPython `SingleInvocationUtils` und S3358 wie `NestedConditionalExpressionCheck`, mit Pfad, Zeile und Regel, Exit 1 bei Befund.
- `scripts/lint.sh` führt es als Prüfung `sonar-python` aus; `.coveragerc-skills` misst es.
- `agent-config.instructions.md`: S5778 aus der Liste „meldet lokal kein Werkzeug“ in den Satz zu `scripts/lint.sh`, dort auch S3358; S1871 eingeschränkt auf nicht benachbarte mehrzeilige Zweige zurück in die Liste. `pyproject.toml`: Kommentar an `SIM`.

Non-Goals: ein Nachbau von S1871, weitere Sonar-Regeln, Änderungen an Sonar-Konfiguration oder `ci.yml`. Keine Breaking Changes, keine APIs, Datenmodelle oder Backend-Komponenten; Security unberührt (Pfadargumente nur unterhalb von Arbeits- und Temp-Verzeichnis). Phase: Agent-Werkzeuge, nicht die Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: lokale Prüfung von S5778 und S3358; Sonar-Liste mit eingeschränktem S1871.

## Impact

`scripts/check_sonar_python.py`, `scripts/lint.sh`, `.coveragerc-skills`, `tests/skills/test_check_sonar_python.py`, `tests/skills/test_lint_script.py`, `.agents/instructions/agent-config.instructions.md`, `pyproject.toml`.
