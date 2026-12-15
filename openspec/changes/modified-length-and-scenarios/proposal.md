# Proposal

## Why

`implement-issue` Schritt 2 verlangt ohne Bedingung, eine neue Pflicht als eigene ADDED-Anforderung anzulegen, statt eine bestehende zu verlängern. Die Designphase in `.agents/skills/refinement-readiness.md`, das Szenario der Spec-Anforderung und der Validator der gepinnten CLI 2.3.0 erlauben dagegen, einen MODIFIED-Text bis 500 Zeichen zu verlängern (#1072). Außerdem regelt die Designphase nicht, dass ein MODIFIED-Block jedes bisherige Szenario tragen muss; ein gestrichenes Szenario bricht erst bei `openspec validate` mit „omits scenario(s)“ ab (#1082, gebündelt).

## What Changes

- `.agents/skills/refinement-readiness.md`, Designphase: Der Satz zum Spec-Wortlaut enthält die vollständige Längenbedingung (ADDED höchstens 500; MODIFIED höchstens 500 oder, wenn schon darüber, nicht länger) und neu die Szenario-Regel (gestrichenes Szenario: REMOVED mit Reason/Migration plus ADDED unter neuem Namen). Der Rückverweis auf `implement-issue` Schritt 2 entfällt.
- `.agents/skills/implement-issue/SKILL.md` Schritt 2: verweist für Länge und gestrichene Szenarien auf die Designphase, statt eine eigene, strengere Fassung zu nennen.

Non-Goals: `openspec-sync-specs/SKILL.md`, Validator, Anforderung „Spec-Länge in der Designphase“.

Security: keine Auswirkung auf App, API oder Daten. Breaking Changes: keine.

Einordnung: Agent-Workflow, keine Produktfunktion; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: MODIFIED „Längengrenze von MODIFIED-Anforderungen vor der Implementierung“, neue Anforderung „Gestrichene Szenarien in der Designphase“.

## Impact

`.agents/skills/refinement-readiness.md`, `.agents/skills/implement-issue/SKILL.md`.
