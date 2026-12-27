# Proposal

## Why

Issue #1243 gab eine Regex als fertigen Diff vor. Tests, Ruff und Review fanden nichts; erst das Sonar-Gate in PR #1266 meldete `python:S8786`. Der Fix kostete einen neuen Head, einen zweiten CI-Lauf und eine zweite Review-Runde. Die Designphase verlangt keinen Abgleich mit der Sonar-Liste, und deren Eintrag zu S8786 nennt zwei Auslöser nicht (#1267).

## What Changes

- `refinement-readiness.md`: Gibt ein Design fertigen Python- oder Shell-Code vor, prüft das Refinement ihn vor `ready` gegen die Sonar-Liste.
- `agent-config.instructions.md`, Eintrag `python:S8786`/`python:S6019`: Ein Lookaround trennt benachbarte Quantoren nicht; bei `search`, `sub`, `split` und `findall` kein offener Quantor am Anfang ohne `^`; paarige Begrenzer per `split` zerlegen, Vorbild `escape_line`.

Non-Goals: keine weiteren Sonar-Regeln, keine lokale Prüfung von S8786, keine Änderung an `scripts/`, keine Regel für vorgegebenen C#-, Dart- oder Swift-Code. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Vorgegebener Code gegen die Sonar-Liste im Refinement“; „Python-Sonar-Regeln für Agent-Skripte“ erhält das Szenario „Regex mit gleich langen Begrenzern“, ihr Anforderungstext bleibt unverändert.

## Impact

- `.agents/instructions/agent-config.instructions.md`
- `.agents/skills/refinement-readiness.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
