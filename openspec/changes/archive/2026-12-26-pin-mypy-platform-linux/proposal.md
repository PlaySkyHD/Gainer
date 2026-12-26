# Proposal

## Why

`scripts/lint.sh` endet unter Windows auf unverändertem `main` mit Exit 1, weil mypy zwei POSIX-Funktionen (`os.fchmod`, `os.geteuid`) nicht kennt. `[tool.mypy]` legt keine Plattform fest, mypy nimmt dann die des Aufrufers. Bei #1232 wurde der fehlende grüne Lauf deshalb zum Review-Befund, obwohl der CI-Job am selben Head grün war (#1262).

## What Changes

- `[tool.mypy]` in `pyproject.toml` setzt `platform = "linux"`, mit einem Kommentar zum Prüfen von Windows-Zweigen.

Non-Goals: `scripts/lint.sh`, die zwei gemeldeten Python-Dateien und `ci.yml`. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Mypy prüft auf jedem Host wie in der CI“. Bestehende Anforderungen bleiben unverändert.

## Impact

- `pyproject.toml`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
