# Proposal

## Why

Die Designphase empfiehlt `wc -m`, um die Länge eines Anforderungstexts zu zählen. Ohne UTF-8-Locale zählt `wc -m` Bytes, Umlaute also doppelt. Beim Liefern von #1246 (PR #1263) meldete es 502 statt 496 Zeichen, scheinbar über der Grenze von 500. Issue: #1264.

## What Changes

- `refinement-readiness.md`, Abschnitt „Designphase im Refinement“, nennt statt `wc -m` einen Python-Einzeiler. Er zählt UTF-16-Einheiten wie die gepinnte OpenSpec-CLI und hängt nicht von der Locale ab.

Non-Goals: die Grenze von 500 Zeichen, die übrigen Regeln des Absatzes, ein eigenes Skript. Keine Breaking Changes. Security: keine Auswirkung, weil sich nur eine Agent-Regel ändert. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Spec-Länge in der Designphase“ zählt unabhängig von der Locale und wie `openspec validate`.

## Impact

- `.agents/skills/refinement-readiness.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
