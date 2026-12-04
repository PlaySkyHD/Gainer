# Proposal

## Why

Seit OpenSpec 2.3.0 (#617) meldet GitHub 19 Dependabot-Warnungen für `tar` in `tools/openspec/package-lock.json`. OpenSpec bringt `skills` 1.9.0 mit, das `tar@^7.5.22` verlangt; behoben sind die Lücken erst in `tar` 8.x. Ohne Eingriff gibt es keinen Update-Pfad, und Dependabot-Läufe scheitern (Issue #629).

## What Changes

- `tools/openspec/package.json`: `"overrides": {"tar": "^8.0.2"}`, Begründung im Feld `description`.
- `tools/openspec/package-lock.json` neu erzeugt; `tar` löst auf 8.x auf.
- Neuer Offline-Test `tests/skills/test_openspec_tooling_lock.py` prüft die `tar`-Version im Lock.

Non-Goals: keine Änderung an `.github/workflows/openspec.yml`, kein Wechsel der OpenSpec-Version, keine weiteren Overrides.

Security: schließt die bekannten `tar`-Lücken der CI-Werkzeugkette. `tar` läuft nur beim Installieren von Skills über `skills`, nicht bei `validate` oder `archive`. Breaking Changes: keine; `skills` nutzt nur `tar.x`, das in 8.x unverändert funktioniert.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung zur `tar`-Version der OpenSpec-Werkzeugkette.

## Impact

- `tools/openspec/package.json`, `tools/openspec/package-lock.json`
- `tests/skills/test_openspec_tooling_lock.py` (neu, läuft in `skills.yml`)
- Keine APIs, Datenmodelle oder Backend-Komponenten; Betrieb außerhalb der privaten Kernjourney.
