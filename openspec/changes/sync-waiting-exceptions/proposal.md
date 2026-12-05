# Proposal

## Why

Die Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“, nimmt nur das Nutzerprofil vom Zusammenfassen wartender Outbox-Einträge aus. Die App fasst aber nur Typen aus `forceableAggregateTypes` (`apps/mobile/lib/data/repositories/sync/local_conflict_recovery.dart`, genutzt in `LocalSyncStore._coalescingTail`) zusammen. Pausenvorgaben (`training-rest-settings`), Körperziel (`body-goal`), wiederverwendbare Mahlzeiten (`reusable-meal`) und Zielplan (`nutrition-target-schedule`) warten deshalb je Speicherung einzeln, ohne dass die Spec das beschreibt (Issue #668). Das Verhalten ist korrekt: `_advanceNextMutationBase` hebt beim Senden die Basis der folgenden Einträge an.

## What Changes

- Spec `offline-sync`, MODIFIED „Ein wartender Stand je Ressource“: alle fünf Ausnahmen mit Grund; neues Szenario „Zwei Änderungen der Pausenvorgaben“.
- Kommentar über `forceableAggregateTypes` verweist auf diese Anforderung als Ort der Ausnahmen.
- Tests in `apps/mobile/test/data/sync/local_sync_store_coalescing_test.dart`: je Ausnahmetyp zwei Offline-Updates bleiben zwei Einträge in Reihenfolge; Wächtertest, dass jeder in `lib/` deklarierte Aggregattyp außerhalb von `forceableAggregateTypes` in der Ausnahmeliste des Tests steht.
- Entscheidung (Nutzer, Issue #668): Variante 1, nur Spec, Tests und Kommentar. Verworfen: Zusammenfassen im Store je Typ (eigene Merge-Logik, Risiko verlorener Offline-Änderungen, kein sichtbarer Nutzen).
- Non-Goals: keine Änderung an `forceableAggregateTypes`, am Zusammenfassen, am Erzwingen bei Konflikten, an `_advanceNextMutationBase`, am Backend oder MCP.
- Security: keine Auswirkungen. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `offline-sync`: Ausnahmen der Anforderung „Ein wartender Stand je Ressource“ vollständig.

## Impact

- Betroffen: `openspec/specs/offline-sync/spec.md`, `apps/mobile/lib/data/repositories/sync/local_conflict_recovery.dart` (nur Kommentar), `apps/mobile/test/data/sync/local_sync_store_coalescing_test.dart`.
