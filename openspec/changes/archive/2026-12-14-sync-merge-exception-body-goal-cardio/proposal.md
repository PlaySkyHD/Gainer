# Proposal

## Why

`.agents/instructions/sync.instructions.md` verlangt ohne Ausnahme Regeln in `three_way_merge.dart` für jeden Typ, den der MCP-Server schreibt. Körperziel (`body-goal`) und Cardio (`cardio-session`) bleiben aber bewusst ohne Zusammenführen: Eine fremde Änderung endet als sichtbarer Konflikt (#833, Design „Bewusst wie beim Körperziel“). Die Ausnahme stand nur im Doc-Kommentar von `supportsThreeWayMerge`; jede Review-Runde von PR #903 prüfte sie erneut (#905).

## What Changes

- `.agents/instructions/sync.instructions.md`: Die Regel zu MCP-geschriebenen Typen nennt die Ausnahme. Ein Typ darf ohne Merge-Regeln bleiben, wenn eine fremde Änderung bewusst als sichtbarer Konflikt endet; Typ und Grund stehen im Doc-Kommentar von `supportsThreeWayMerge` und in der Spec `offline-sync`, Anforderung „Ausnahmen vom Zusammenführen fremder Änderungen“. Erzwingbar muss der Typ nicht sein. Heute gilt das für `body-goal` und `cardio-session`.
- Spec `offline-sync`: neue Anforderung „Ausnahmen vom Zusammenführen fremder Änderungen“. Abweichend von „Fremde Änderungen zusammenführen“ werden Körperziele und Cardio-Einheiten nicht zusammengeführt; Szenarien für Cardio und Körperziel.
- Spec `agent-workflows`: neue Anforderung „Ausnahme vom Drei-Wege-Merge in den Sync-Instructions“.

Non-Goals: kein App-Code, keine Merge-Regeln für Cardio oder Körperziel, keine Änderung an `forceableAggregateTypes` oder am Doc-Kommentar von `supportsThreeWayMerge` (nennt beide Typen schon). MCP-Skills unter `src/Gainer.Api/Mcp/Skills` bleiben unverändert, das Verhalten ändert sich nicht.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `offline-sync`: neue Anforderung, die Körperziel und Cardio vom Zusammenführen ausnimmt.
- `agent-workflows`: neue Anforderung zur Ausnahme in den Sync-Instructions.

## Impact

Nur Agent-Instruction und Specs; das bestehende Verhalten der App wird dokumentiert. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Phase: Agent-Workflow, keine Kernjourney.
