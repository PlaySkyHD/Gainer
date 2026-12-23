# Proposal

## Why

`tests/skills/test_check_shared_swift.py` hält die Dateilisten `SOURCES` und `TESTS` aus `scripts/check_shared_swift.sh` ein zweites Mal als `LISTED_SOURCES` und `LISTED_TESTS`. Wer eine neue Swift-Datei wie verlangt nur im Skript einträgt, macht den CI-Job „Static analysis and Python tests“ rot: Der Test legt die Datei im Testbaum nicht an, und das Skript endet mit Exit 2. In PR #1160 kostete das einen Fix-Commit und einen vollen CI-Lauf (#1167).

## What Changes

- Der Test liest beide Listen aus dem Skript, statt sie zu kopieren.
- Fehlt ein Array oder ist es leer, bricht der Test mit „<Array> missing or empty in …“ ab.

Non-Goals: Änderungen an `scripts/check_shared_swift.sh` oder `ios.instructions.md`. Dateinamen in einzelnen Testfällen bleiben. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Test der Swift-Prüfung liest die Dateilisten aus dem Skript“. „Linux-Prüfung des geteilten Watch-Swift-Codes“ bleibt unverändert.

## Impact

- `tests/skills/test_check_shared_swift.py`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
