# Proposal

## Why

`tests/skills/test_check_sonar_python.py` legt sein Temp-Verzeichnis in der Repo-Wurzel an. `scripts/lint.sh` listet neue Dateien mit `git ls-files --cached --others --exclude-standard` und nimmt diese flüchtigen Dateien auf. Laufen beide gleichzeitig, scheitert Lint an bereits gelöschten Dateien, obwohl der Diff damit nichts zu tun hat (#1254).

## What Changes

- Die Testdatei legt ihr Verzeichnis mit `tempfile.TemporaryDirectory()` im Temp-Verzeichnis des Systems an.
- Die Spec sagt zu, dass Skill-Tests temporäre Dateien außerhalb des Arbeitsbaums anlegen.

Non-Goals: `scripts/lint.sh`, `scripts/check_sonar_python.py`, `.gitignore` und eine eigene Prüfung der Regel. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Skill-Tests legen temporäre Dateien außerhalb des Repositorys an“. Bestehende Anforderungen bleiben unverändert.

## Impact

- `tests/skills/test_check_sonar_python.py`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
