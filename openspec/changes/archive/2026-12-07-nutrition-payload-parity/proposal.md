# Proposal

## Why

In PR #713 (Issue #711) gab `NutritionEntry.toJson()` das neue `localTime` aus, `SyncPayloadCodec._nutritionEntriesPayload` übertrug es aber zunächst nicht an den Server. Ein Outbox-Test blieb grün; erst das Review fand die Lücke. Es fehlt ein Test, der die vollständige Menge serialisierter Modellfelder von Ernährungseinträgen und Gerichtsbestandteilen gegen den tatsächlich gesendeten Server-Payload abgleicht (Issue #715).

## What Changes

- Neuer Test `apps/mobile/test/data/sync/nutrition_payload_parity_test.dart`: erzeugt echte `NutritionEntry`-, `NutritionDayTemplate`- und `ReusableMealComponent`-Instanzen, übergibt deren Modell-JSON über die öffentliche Methode `SyncPayloadCodec.serverPayload` und prüft Operation, Schlüsselmenge und Werte anhand einer expliziten Zuordnung (direkte Felder, abgeflachte `per100Grams`-Nährwerte, Auslassung `totals`).
- Unbekannte serialisierte Modellschlüssel ohne Zuordnung, verwaiste Zuordnungsregeln und veränderte Payload-Werte lassen den Test mit Feldpfad scheitern; Negativfälle belegen das.

Non-Goals: keine Änderung am Produktionscodec, am Serververtrag, an Sync-Feldern oder Protokollversion; keine Backend-DTO-Generierung; kein Abgleich nicht serialisierter Klassenmember.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle, UI, Motion oder Privacy-Artefakte betroffen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `offline-sync`: neue Anforderung „Ernährungs-Payload-Parität prüfen“.

## Impact

Nur Testcode unter `apps/mobile/test/data/sync/`. Laufzeitverhalten, Offline-/Retry-/Kontoverhalten und Datenverarbeitung bleiben unverändert. Fachverträge in `meal-tracking` bleiben unverändert, daher kein Delta dort.
