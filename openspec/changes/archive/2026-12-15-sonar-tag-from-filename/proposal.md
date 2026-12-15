# Proposal

## Why

Der Sonar-Belegweg in `.agents/skills/refinement-readiness.md` sagt „`<ref>` ist der Tag der Plugin-Version“, nennt aber nicht das Feld. `api/plugins/installed` liefert in `version` etwa `10.38 (build 16364)`, der Tag `10.38.0.16364` in `SonarSource/sonar-dotnet` steht nur in `filename` (`sonar-csharp-enterprise-plugin-10.38.0.16364.jar`). Aus `version` abgeleitet (`refs/tags/10.38`) liefert die Git-API ein Array aller Tags mit diesem Präfix statt eines Refs (#1073).

## What Changes

- `.agents/skills/refinement-readiness.md`, Sonar-Teil des Punkts zum Fremdwerkzeug-Verhalten: „`<ref>` ist der Tag der Plugin-Version;“ wird zu „`<ref>` ist der Tag der Plugin-Version aus `filename` (etwa `sonar-csharp-enterprise-plugin-10.38.0.16364.jar` → `10.38.0.16364`; `version` zeigt `10.38 (build 16364)`);“. Der Halbsatz zu sonar-python ohne Tags bleibt.
- Spec `agent-workflows`, Anforderung „Sonar-Regelquelle im Refinement“: Text unverändert (491 Zeichen, eine Verlängerung überschritte 500), neues Szenario „Ref aus dem Dateinamen des Plugins“; beide bestehenden Szenarien bleiben.

Non-Goals: Wege für sonar-python (`master` mit SHA) und Dart.

Security: keine Auswirkung auf App, API oder Daten. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: Szenario zur Anforderung „Sonar-Regelquelle im Refinement“.

## Impact

`.agents/skills/refinement-readiness.md`, `openspec/specs/agent-workflows/spec.md`.
