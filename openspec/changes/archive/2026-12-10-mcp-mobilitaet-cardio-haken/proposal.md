# Proposal

## Why

Im Training führt der Nutzer in der App einen Block „Dehnen & Mobilität“ mit Einträgen aus dem Mobilitätskatalog und hakt die Cardio-Blöcke des Plans ab, auch in abgeschlossenen Trainings. Über den KI-Connector (MCP) lesen `get_workout` und `get_workout_summary` beides nur; `log_workout` und `update_workout` können weder Mobilitätseinträge schreiben noch einen Cardio-Block abhaken (#835, Folge-Issue der MCP-Parität #818).

## What Changes

- `log_workout` nimmt das optionale Argument `mobilityEntries` (bis zu 50 Einträge `{ mobilityExerciseId, durationSeconds }` in Reihenfolge; „je Seite“ übernimmt der Server aus dem Katalog). Mit Plan übernimmt das Training dessen Cardio-Blöcke mit neuen IDs wie ein in der App aus dem Plan gestartetes Training; das neue Argument `completedCardioBlockIds` (IDs der Plan-Blöcke aus `get_training_plan`) hakt Blöcke ab. Das Ergebnis zeigt Namen der Mobilitätseinträge und den Erledigt-Stand der Blöcke einschließlich Grund `cardioSession`. Der Schlüssel gegen Doppeleinträge enthält die neuen Argumente.
- `update_workout` nimmt `mobilityEntries` (Liste ersetzt, leere Liste entfernt, ohne Argument unverändert; `mobilityEntryId` aus `get_workout` behält die ID) und `cardioBlocks` (`{ cardioBlockId, completed }` setzt oder nimmt den Haken von Hand; nicht genannte Blöcke bleiben). Ein durch eine Cardio-Einheit erledigter Block lässt sich wie in der App nicht zurücknehmen: das Tool nennt den Grund und ändert nichts. Die Bestätigungsfrage nennt geänderte Mobilitätseinträge und Haken.
- `GainerMcpGuidance.Instructions` und der Skill `fitness-data-principles` nennen Dehnen & Mobilität und den Cardio-Haken bei „finished workouts“ und in der Tabelle „Log and change data“.
- Keine Breaking Changes: neue Argumente sind optional; ohne sie verhalten sich die Tools wie bisher, außer dass `log_workout` mit Plan nun dessen Cardio-Blöcke übernimmt (wie die App).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: Anforderung „Cardio-Blöcke in get_workout“ geändert (Abhaken über `update_workout` und `log_workout` statt „kein Tool zum Abhaken“); neue Anforderungen „Dehnen & Mobilität über MCP schreiben“ und „Cardio-Blöcke über MCP abhaken“.

## Impact

- **MCP/Backend:** `GainerWorkoutWriteTools` (`log_workout`, `update_workout`: Argumente, Beschreibungen, Bestätigungstext, Ergebnis, Deduplizierung), neue Eingabe-Records in `TrainingWriteSupport.cs`, neue Hilfsklassen für Mobilitätseinträge und Cardio-Blöcke eines Trainings, `GainerMcpTools.CardioDaysAsync` für den Tag vor dem Speichern, `GainerMcpGuidance`, `Skills/fitness-data-principles/SKILL.md`. Genutzt werden die bestehenden `IMobilityCatalogQueries.ListAsync`, `ICardioSessionQueries.ListAsync`, `ITrainingPlanQueries` und `WorkoutValues.MobilityEntries`/`CardioBlocks`.
- **Datenmodell und Sync:** keine Änderung, keine Migration, keine Erhöhung des Sync-Protokolls. Die App führt `mobilityEntries` und `cardioBlocks` ab Protokoll 7 je als einen Wert zusammen; Trainings-Writes verlangen schon Protokoll 15.
- **Security:** Nutzer aus `IUserContext`; Trainings und Pläne anderer Nutzer verhalten sich wie unbekannte (Query-Filter). Der Mobilitätskatalog ist global und nur lesbar. `update_workout` bleibt `Destructive = true` mit Bestätigung, `log_workout` ohne Bestätigung wie bisher. Keine Fitnessdaten in Logs.
- **Datenschutz:** keine neue Kategorie, kein neuer Empfänger, keine neue Speicherung; Trainingsdaten über den Assistenten stehen bereits in der Datenschutzerklärung (`deploy/Caddyfile`, `handle /datenschutz`). Privacy-Manifeste unverändert, die App ändert sich nicht.
- **Non-Goals:** Cardio-Blöcke im Training anlegen oder entfernen (geht nur über den Plan, wie in der App), eigenständige Mobilitätseinheiten, Cardio-Einheiten selbst (#833, #834), App-Änderungen.
- **Phase:** private Kernjourney (KI-Connector, Parität zur App).
