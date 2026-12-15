# Proposal

## Why

`implement-issue` Schritt 2 verlangt, den Anforderungstext „unter 500 Zeichen“ zu halten. `refinement-readiness.md` und die Hauptspec-Anforderung „Spec-Länge in der Designphase“ erlauben dagegen „höchstens 500“. Die gepinnte OpenSpec 2.3.0 warnt erst bei mehr als 500 Zeichen (`MAX_REQUIREMENT_TEXT_LENGTH = 500`, Vergleich `length > 500`). Eine Anforderung mit genau 500 Zeichen besteht also Design und Validator, verstößt aber gegen Schritt 2. In PR #1043 führte das zu einer unnötigen Kürzung (#1046).

## What Changes

- `.agents/skills/implement-issue/SKILL.md` Schritt 2: „unter 500 Zeichen halten“ wird zu „höchstens 500 Zeichen halten“; der Rest des Satzes bleibt.
- MODIFIED der agent-workflows-Anforderung „Längengrenze von MODIFIED-Anforderungen vor der Implementierung“: Text und Szenario nennen „höchstens 500 Zeichen“; neues Szenario für genau 500 Zeichen.

Non-Goals: weitere Längenregeln, `refinement-readiness.md` (nennt bereits „höchstens 500“), andere Specs mit fachlichen 500er-Grenzen. Keine Breaking Changes, keine APIs, Datenmodelle oder Backend-Komponenten; Phase: Agent-Werkzeuge, nicht die Kernjourney. Security: keine Auswirkung.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Die Längengrenze in `implement-issue` Schritt 2 lautet „höchstens 500 Zeichen“ statt „unter 500 Zeichen“.

## Impact

`.agents/skills/implement-issue/SKILL.md` (Schritt 2) und die Hauptspec `openspec/specs/agent-workflows/spec.md` nach dem Archivieren.
