# Proposal

## Why

Mit #422 gibt es einen Katalog für Dehnen, Mobilität und Faszienrolle, aber im Training lässt er sich nicht erfassen. Nutzer dehnen nach dem Krafttraining und wollen das mit Dauer statt Gewicht × Wiederholungen festhalten, ohne dass es Volumen, Rekorde oder Alternativen verfälscht (Teil von #407, Issue #423).

## What Changes

- Neue Kindtabelle `training.workout_mobility_entries` mit Eintrags-ID, Katalog-ID (FK auf `mobility_exercises`), Position, Dauer in Sekunden (5–1.800, bei „je Seite“ je Seite) und kopiertem `perSide`. Migration `AddWorkoutMobilityEntries`.
- `WorkoutValues` erhält das optionale Feld `mobilityEntries`, der Workout-Snapshot liefert es immer. `null` lässt gespeicherte Einträge unverändert (ältere Apps), eine leere Liste löscht, eine Liste ersetzt; Löschen wird vor dem Einfügen in derselben Transaktion gespeichert. Kein Protokoll-Bump.
- Einträge sind keine `WorkoutSet`s: Volumen, Statistik, Muskelvolumen, Rekorde, Vorwerte und Alternativen bleiben unberührt, ein Test sichert das ab.
- App: Modell und Codec, Karte „Dehnen & Mobilität“ im Trainingsscreen mit Auswahl-Sheet aus dem Katalog, Stepper ±15 s, „je Seite“, Wischen zum Löschen und Timer (zwei Phasen bei „je Seite“), Anzeige in Zusammenfassung/Detail und Tagebuch. Dreiwege-Merge behandelt die Liste als einen Wert.
- MCP: `get_workout` liefert die Einträge mit Name, Dauer, „je Seite“ und Gesamtdauer. Kein Schreiben per MCP; die bestehenden Schreib-Tools senden kein Feld und lassen Einträge damit unverändert.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: neue Anforderungen zu Erfassung, Timer, Sync und Anzeige des Blocks.
- `training-statistics`: „Datengrundlage der Kennzahlen“ schließt Mobilitätseinträge ausdrücklich aus.
- `offline-sync`: „Protokoll 7 führt Trainingstypen zusammen“ behandelt die Mobilitätseinträge eines Trainings als einen Wert.
- `ai-connector`: „Lesende Tools“ erhält ein Szenario für den Block in `get_workout`.

## Impact

Backend: `Workout.cs` (neue Entität `WorkoutMobilityEntry`), `WorkoutMutations`, `WorkoutValidation`, `AppDbContext`, Migration, `WorkoutMutationHandler`, `WorkoutSnapshots`, `WorkoutHistoryQueries`, `ExerciseMergeMutationHandler`, MCP-Lesetool und Ergebnis-Records, Skill. App: `workout_model.dart`, `sync_payload_codec.dart`, `three_way_merge.dart`, Workout-ViewModel und Trainings-UI. Die Anforderung zur Volumenzählung steht in `training-statistics` und wird dort statt in `training-session` geändert.
