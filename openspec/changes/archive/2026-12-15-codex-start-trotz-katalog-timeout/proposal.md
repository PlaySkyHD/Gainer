# Proposal

## Why

`orchestrator_capabilities` meldet für Codex zeitweise `canRunCrossProviderChildTask: false` mit der einzigen Einschränkung „Timed out while checking Codex app-server provider status.“, obwohl `delegate_task` an Codex danach startet und ein vollständiges Review liefert (PR #1095). Der Punkt **Nichtverfügbarkeit** in `code-review` wertet diesen Katalogwert als Nichtverfügbarkeit und unterscheidet nicht zwischen fehlendem Provider und gescheiterter Statusprüfung (Issue #1097).

## What Changes

- `code-review`, Punkt **Nichtverfügbarkeit**: Ist der Timeout der Statusprüfung die einzige Einschränkung des Codex-Providers, je Runde genau einen `delegate_task` nach Punkt Start versuchen. Lehnt delegate_task ab (etwa `provider_unavailable`) oder scheitert der Task, gelten die übrigen Regeln des Punkts. Andere Einschränkungen lösen keinen Start aus.
- Die Wiederholungsregel nach Nutzungslimit (`-retry1`) und die `clientRequestId` `review-<issue>-codex-round<n>` bleiben unverändert.

Non-Goals: `review_brief.py`, `merge-gate.md`, der T3-Katalog selbst, die Claude-Provider-Regel in Schritt 2. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Codex-Start trotz Timeout der Katalog-Statusprüfung“; „Zusätzliches Codex-Review je Runde“ und „Codex-Wiederholung nach Nutzungslimit mit Reset-Zeit“ bleiben unverändert.

## Impact

`.agents/skills/code-review/SKILL.md`, Abschnitt „Zusätzliches Codex-Review“ (Punkt Nichtverfügbarkeit); Hauptspec `openspec/specs/agent-workflows/spec.md`.
