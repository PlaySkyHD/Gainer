# Proposal

## Why

Der Eintrag `python:S8786`/`python:S6019` in `agent-config.instructions.md` verbietet bei `search`, `sub`, `split` und `findall` ein `+` oder `*` am Anfang ohne `^`, empfiehlt aber im nächsten Satz `\s+(\S.*)`. Wer diese Abhilfe in `re.search` übernimmt, bekommt wieder S8786 (#1273).

## What Changes

- `agent-config.instructions.md`, Eintrag `python:S8786`/`python:S6019`: Das Beispiel für disjunkte Klassen lautet `^\s+(\S.*)`.

Non-Goals: keine weiteren Sonar-Regeln, keine lokale Prüfung von S8786, keine Änderung an `scripts/` oder `refinement-readiness.md`. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „Python-Sonar-Regeln für Agent-Skripte“ erhält das Szenario „Abhilfe-Regex in einer Teilsuche“, ihr Anforderungstext bleibt unverändert.

## Impact

- `.agents/instructions/agent-config.instructions.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
