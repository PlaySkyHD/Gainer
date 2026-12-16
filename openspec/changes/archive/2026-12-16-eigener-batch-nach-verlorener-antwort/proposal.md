# Proposal

## Why

Geht die Antwort auf eine eigene, vom Server schon angewendete Mutation verloren (Timeout, 5xx) und zieht die App danach den zugehörigen Batch, behandelt sie ihn anders als nach bestätigter Antwort (#940, #941 zusammengelegt). Die Ursprungszeile wartet dann noch in der Outbox. Folgen:

- Eine eigene Löschung wird zum Konflikt `server_deleted_local_pending`, obwohl niemand sonst geschrieben hat; bei `training-schedule` bleibt statt der Löschmarke die alte Arbeitskopie mit Status `pending` ohne wartende Zeile.
- Bei `user-profile` und `training-rest-settings` bleibt nach „Erneut senden“ eine Arbeitskopie ohne die fremde Änderung stehen, Status `pending`, ohne dass eine Zeile wartet.

Beide Befunde stammen aus dem TLA+-Modell (`formal/sync`, README „Befunde“).

## What Changes

- Der Pull eines eigenen Batches behandelt dessen Ursprungszeile so, als wäre sie schon bestätigt. Nach verlorener Antwort nimmt er damit denselben Weg wie nach bestätigter Antwort: Löschung ohne Konflikt, Löschmarke `clean` für `training-schedule`, Serverstand für Upserts.
- Warten weitere eigene Zeilen derselben Ressource, bleibt das Verhalten unverändert. Fremde Batches sind unverändert.
- Das Modell `formal/sync` übernimmt die Regel: `OwnTombstoneIsOwn` und `OwnBatchAdoptsServer` stehen in allen Konfigurationen auf `TRUE`, die Ausnahmen in den Invarianten entfallen, die Befund-Läufe in `scripts/check_tla.sh` werden zu Gegenproben.

Non-Goals: Server, Sync-Protokoll (`nativeSyncProtocolVersion` bleibt), Konfliktansicht, `retryConflictOnCurrentServerVersion`, Tagesübernahme. Security-Auswirkungen: keine; der Nutzer bleibt aus der Sitzung abgeleitet, es fließen keine neuen Daten. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `offline-sync`: Anforderung „Unterbrechung und Retry ohne Datenverlust“ bekommt das Szenario „Antwort auf eigene Änderung geht verloren“.

## Impact

- App: `apps/mobile/lib/data/repositories/sync/sync_repository.dart` (`_waitingRows`, `_applyTombstone`, `_applyUpsert`), Tests in `apps/mobile/test/data/sync/sync_reliability_test.dart`.
- Modell: `formal/sync/Sync.tla`, alle fünf `.cfg`, `formal/sync/README.md`, `scripts/check_tla.sh`.
- Keine APIs, Datenmodelle, Backend-Komponenten oder MCP-Tools betroffen.
- Gehört zur privaten Kernjourney (Offline erfassen und synchronisieren).
