# Proposal

## Why

Seit `add-mcp-write-tools` kann ein verbundener Assistent Ernährung, Wasser, Check-ins, Gewichtsziel und Strava-Export schreiben. Training und Übungen fehlen noch: „trag mein Training von gestern ein“, „mach mir aus Push und Pull einen Zyklus mit Ruhetag“, „verschieb das Beintraining auf Samstag“, „leg Kabelzug als eigene Übung an“. Der Server ist schon zweiter Schreiber mit Fast-Forward beim Senden und Drei-Wege-Merge in der App. Die App führt aber nur Ernährungs-, Wasser- und Check-in-Stände zusammen; eine Serveränderung an einem Trainingsplan würde bei ihr zum sichtbaren Konflikt.

## What Changes

- **Drei-Wege-Merge für Trainingstypen (Protokoll 7).** Die App führt fremde Änderungen an Trainingsplänen, dem Rhythmus, Trainings und eigenen Übungen mit ihren wartenden Änderungen zusammen: Planeinträge je `entryId`, Übungen eines Trainings je `workoutExerciseId`; die Sätze einer Übung, Slots, Verschiebungen und Ausnahmen des Rhythmus sowie Muskellisten gelten je als ein Wert. Archivieren auf der fremden Seite gegen eine eigene Änderung ist ein Konflikt, ebenso ein neuer Rhythmus der einen gegen eine Verschiebung oder verlegtes Training der anderen Seite.
- **Protokoll 7.** `SyncProtocol.CurrentVersion`, `SyncResourceProtocol.CurrentVersion` und `nativeSyncProtocolVersion` steigen auf 7. Kein Ressourcentyp kommt hinzu; Apps mit Protokoll 5 und 6 synchronisieren weiter.
- **Schreiben von Trainingsdaten nur mit Protokoll 7.** `IConnectorWriter` nimmt ein Mindestprotokoll; Trainings-Tools verlangen 7, die Ernährungs-Tools weiter 6.
- **13 Schreib-Tools:** `save_training_plan`, `archive_training_plan`, `reorder_training_plans`, `save_training_schedule`, `reschedule_workout`, `shift_training_schedule`, `delete_training_schedule`, `log_workout`, `update_workout`, `delete_workout`, `save_exercise`, `archive_exercise`, `merge_exercises`. Sie folgen den Regeln der App (Vorwertquelle, Namens- und Typ-Snapshots, Satztypen, Supersets, Tagesaktionen des Rhythmus), lösen Übungen und Pläne per ID oder Namen auf und behalten die IDs der Einträge, Übungen und Sätze, die ein Aufruf nicht ändert.
- **Kein Zugriff auf das laufende Training.** Ein Training ohne Ende nimmt das Telefon auf; der Server ändert und löscht es nicht und führt keine Übung zusammen, die es nutzt.
- Lese-Tools nennen die IDs, die die Schreib-Tools behalten: `entryId` in Plänen, `workoutExerciseId` und `supersetId` in `get_workout`.
- Server-Anweisungen und Skill `fitness-data-principles` nennen die neuen Tools; nur Cardio bleibt der App vorbehalten.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: Schreib-Tools für Training und eigene Übungen, Protokollgrenze je Bereich, Wiederholungsschutz und Anweisungen.
- `offline-sync`: Protokoll 7 führt Trainingstypen zusammen.

## Impact

- Backend: `Gainer.Core` (Mindestprotokoll und Trainings-Handler in `IConnectorWriter`, gespeicherter Rhythmus in `ITrainingScheduleQueries`, Übungssuche in `IExerciseCatalogQueries`), `Gainer.Infrastructure` (`ConnectorWriter` mit Wächter für das laufende Training, Projektion in einer laufenden Transaktion), `Gainer.Api` (vier Tool-Klassen, Registrierung, Anweisungen, Skill), Protokollkonstanten. Kein neuer HTTP-Vertrag, keine Migration.
- App: Protokoll 7 und Merge-Regeln für `training-plan`, `training-schedule`, `workout` und `custom-exercise`.
- Alte Apps: Mit Protokoll 6 als Schreibgerät schreibt der Assistent weiter Ernährung, aber kein Training; Muskelkorrekturen eigener Übungen werden bei ihnen wie bisher zum sichtbaren Konflikt.
