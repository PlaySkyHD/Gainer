# Proposal

## Why

Zwei Fehlerarten fand erst das Review, weil die Instructions den Fall nicht nennen (#1295, darin #1302): Bei einer Pause bis 9999-12-31 warf C#, während Dart mit dem Jahr 10000 weiterrechnete (PR #1292). Und ein zweiter fremder Serverstand vor der eigenen Bestätigung machte aus gesetzten 300 ml Wasser still 600 ml (PR #1296).

## What Changes

- `backend.instructions.md`: Der differenzielle Vergleich enthält Fälle am Kalenderende, wenn ein Diff mit einem gespeicherten Datum weiterrechnet.
- `sync.instructions.md`: Eine Merge-Regel für wartende Änderungen gilt auch für den zweiten fremden Stand und bekommt dafür einen Test.

Non-Goals: Änderungen am Code; der bekannte Verstoß bei der Tagesübernahme von Wasser ist #1300. Keine Breaking Changes. Security: keine Daten betroffen. Zuordnung: Agent-Workflow, kein Produktverhalten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: zwei neue Anforderungen an die Instructions.

## Impact

- `.agents/instructions/backend.instructions.md`, `.agents/instructions/sync.instructions.md`
