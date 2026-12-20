# Proposal

## Why

In PR #1130 war `scripts/lint.sh` lokal grün, SonarCloud meldete aber BLOCKER `python:S3516` in `scripts/apple_doc.py` (`missing()` gab auf beiden Wegen `2` zurück). Der Fix kostete einen weiteren Push, einen CI-Lauf und eine Review-Runde. `scripts/check_sonar_python.py` kennt S3516 nicht; die Regel steht nur als Satz in `.agents/instructions/agent-config.instructions.md`. Der Befund lässt sich mechanisch erkennen (Issue #1131).

## What Changes

- `scripts/check_sonar_python.py` meldet `python:S3516` als engere Annäherung an SonarPython `InvariantReturnCheck`: eine Funktion mit mindestens zwei eigenen `return`-Anweisungen, die alle dasselbe Literal zurückgeben, deren letzte Anweisung ein `return` ist und deren Rumpf kein `raise` enthält.
- Tests in `tests/skills/test_check_sonar_python.py` für Treffer und Nicht-Treffer.
- `agent-config.instructions.md`: S3516 wandert aus der Liste „Diese Befunde meldet lokal kein Werkzeug“ in die Aufzählung zu `scripts/check_sonar_python.py`; die Abhilfe für SessionStart-Hooks und CLI-Exitcodes bleibt.

Non-Goals: keine vollständige Nachbildung des Sonar-Kontrollflussgraphen, keine Gleichheit von Variablen über ihre Bindung, keine Änderung an `scripts/lint.sh`. Keine Security-Auswirkungen, keine Breaking Changes. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Agent-Werkzeug, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur lokalen Prüfung von `python:S3516`; die Anforderung „Python-Sonar-Regeln für Agent-Skripte“ verortet S3516 im Punkt zu `scripts/lint.sh` statt in der Liste ohne lokales Werkzeug.

## Impact

`scripts/check_sonar_python.py`, `tests/skills/test_check_sonar_python.py`, `.agents/instructions/agent-config.instructions.md`, `openspec/specs/agent-workflows/spec.md`. `scripts/lint.sh` führt die Prüfung über den bestehenden Schritt `sonar-python` aus.
