# Proposal

## Why

Kommt ein Lauf oder eine andere Einheit nicht oder falsch aus Apple Health an, fehlt sie in Gainer. Die App kann Cardio nur live aufzeichnen oder aus Apple Health übernehmen. Der Nutzer möchte die Einheit dann über den KI-Assistenten nachtragen (#834, Folge-Issue von #818; Nutzerentscheidung vom 2026-12-10). Das ist eine MCP-eigene Funktion ohne eigene Eingabe in der App; die Paritätsregel erlaubt sie, verlangt aber, dass die App das Geschriebene mit sichtbarer Herkunft zeigt.

## What Changes

- Neues Schreib-Tool `log_cardio_session` (`ReadOnly = false`, nicht destruktiv, ohne `confirmationToken`, über `ConnectorWriteDeduplicator.RunOnceAsync` mit `again`): Pflicht sind `activityType` (ein Wert von `CardioActivityTypes.Known`), `date` (heute bis 30 Tage zurück), `startTime` (HH:mm, Europe/Berlin) und `durationMinutes` (1–1440, Ende nicht in der Zukunft); optional `distanceKm` (0–1000), `energyKcal` (0–20 000), `averageHeartRateBpm` (25–250), `notes` (höchstens 2000 Zeichen). Ergebnis wie `get_cardio_session`.
- Doppel-Schutz im Server: Überschneidet sich die neue Einheit zu mindestens 50 % der kürzeren Dauer mit einer gespeicherten Einheit beliebiger Herkunft (dieselbe Regel wie beim Health-Import), lehnt das Tool ab, nennt die vorhandene Einheit (Sportart, Start, Dauer, Herkunft) und verweist auf `update_cardio_session`.
- Neue Herkunft `manual` (`CardioSessionSources.Manual`) in Server und App. `SourceName` ist der Name der verbundenen App.
- Neues optionales Feld `AverageHeartRateBpm` an der Cardio-Einheit (Server mit Migration, App-Modell, Sync). Das Lesemodell (`list_cardio_sessions`, `get_cardio_session`, Tagebuch, Detailansicht) nutzt es, wenn die Pulsreihe kein Signal hat.
- Energie nach #820: Mit `energyKcal` gilt `manual`; ohne Angabe schätzt der Server mit `UnitEnergy` (`speed` bei Gehen oder Laufen im gültigen Tempobereich, sonst `met`); ohne Körpergewicht bleiben Energie und Methode leer.
- Sync-Protokoll 17: `CardioSession` verlangt Protokoll 17 (`SyncProtocol.ManualCardioVersion`, `SyncResourceProtocol.ProtocolSeventeen`, `nativeSyncProtocolVersion`); `log_cardio_session` verlangt einen aktiven Schreiber auf Protokoll 17.
- App: Herkunft `manual` im Modell, Zeile „Nachgetragen“ mit App-Namen an der Stelle der Import-Zeile, der automatische Export nach Apple Health überspringt `manual` (Einzeln sichern bleibt), Ø-Puls aus dem Feld im Tagebuch und in der Detailansicht.
- Strava: Der Worker reiht `manual` nicht automatisch ein; Einzeln senden (App und `send_cardio_session_to_strava`) bleibt erlaubt und legt die Aktivität über `POST /activities` („createActivity“) statt per TCX-Upload an; die Aktivitäts-ID landet im Ledger.
- Guidance (`GainerMcpGuidance.Instructions`) und Skill `fitness-data-principles` nennen das Tool, die Tabelle „Log and change data“ bekommt eine Zeile; nachgetragene Energie fließt nicht in den Aktivitätsausgleich.
- **Breaking Change im Sync:** Apps unter Protokoll 17 erhalten keine Cardio-Einheiten mehr und werden zum Update aufgefordert, wie bei Protokoll 9 und 15.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: neue Anforderung „Cardio über MCP nachtragen“ (Kriterien 1–4 und 8); „Herkunft in den Cardio-Tools“ um `manual` und den Ø-Puls ohne Reihe ergänzt; „Keine Doppeleinträge durch Wiederholung“ nennt `log_cardio_session`.
- `cardio`: neue Anforderung „Nachgetragene Einheiten“ (Herkunftszeile, Ø-Puls im Tagebuch und Detail, Import überspringt sie); „Cardio automatisch in Apple Health sichern“ nimmt `manual` aus.
- `strava-export`: „Importierte Einheiten nicht exportieren“ wird „Importierte und nachgetragene Einheiten nicht automatisch exportieren“, dazu der Versand über `createActivity`.
- `training-session`: „Cardio-Block automatisch erledigt“ gilt ausdrücklich auch für nachgetragene Einheiten.
- `offline-sync`: neue Anforderung „Nachgetragene Cardio-Einheiten in Protokoll 17“.

## Impact

- **MCP/Backend:** neue Klasse `GainerCardioLogTools` mit `log_cardio_session`, Registrierung in `GainerConnectorExtensions`; `IConnectorWriteSession.CreateCardioSessionAsync` mit Überschneidungsprüfung in `ConnectorWriter.Training.cs`; `CardioSessionOverlap` (Core) mit der Regel des Imports; `CardioSessionSources.Manual`; `CardioSession.AverageHeartRateBpm` mit Validierung (25–250), EF-Mapping, Check-Constraints und Migration; `CardioSessionValues`/`CardioSessionSnapshot`/`CardioSessionSummary` mit dem Feld; `CardioSessionQueries` und `GainerCardioTools` nutzen es ohne Signal; `update_cardio_session` reicht es durch; der Name der verbundenen App kommt aus einer gemeinsamen Hilfe mit `submit_feedback`.
- **Strava:** `IStravaApiClient.CreateActivityAsync`, `StravaActivityContent.ForManualCardio`, `StravaExportProcessor` (Ausschluss beim Einreihen, Versandweg für `manual`).
- **Sync:** `SyncContracts`, `SyncResourceProtocol`, `nativeSyncProtocolVersion` auf 17 (die beim Merge nächste freie Nummer; #823 erhöht sie ebenfalls); OpenAPI unverändert, weil sich keine HTTP-Verträge ändern.
- **App:** `cardio_session.dart`, `cardio_repository.dart` (Bereinigung), `sync_payload_codec.dart`, `health_workout_auto_exporter.dart`, `cardio_detail_screen.dart`, `calendar_day_view.dart`, `sync_protocol.dart`.
- **Security:** Nutzer nur aus `IUserContext`; die Überschneidungsprüfung sieht über den Query-Filter nur eigene Einheiten; das Tool fehlt ohne Schreibrecht. Keine Fitnessdaten in Logs. Der App-Name stammt aus der eigenen Connector-Sitzung des Nutzers.
- **Datenschutz:** Herzfrequenz, Trainings und Strava stehen schon in der Datenschutzerklärung (`deploy/Caddyfile`, `handle /datenschutz`); kein neuer Empfänger, keine neue Kategorie. Privacy-Manifeste (Runner, WidgetExtension) unverändert, weil Erhebung, Zwecke, Tracking und Required-Reason-APIs gleich bleiben.
- **Non-Goals:** Nachtragen in der App, GPS-Sportarten (#823), Ändern und Löschen (#833, gemergt), Ersetzen einer nachgetragenen Einheit durch einen späteren Health-Import (der Import überspringt sie), automatischer Export nachgetragener Einheiten.
- **Phase:** private Kernjourney (KI-Connector).
