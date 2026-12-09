# Proposal

## Why

Trainingspläne enthalten nur Kraftübungen. Cardio wie 5 Minuten lockerer Crosstrainer vor und 10 Minuten lockeres Cardio nach dem Krafttraining steht heute als Freitext in der Plannotiz. So lässt es sich weder im Training anzeigen noch abhaken, und Assistenten können es über die MCP-Tools nicht strukturiert lesen oder setzen.

## What Changes

- Neue Kindtabelle `training.training_plan_cardio_blocks`: Block-ID, Position, Lage (`before`/`after` des Kraftteils), Art (`warmup`, `cooldown`, `standalone`), Sportart (bekannter Cardio-Typ, z. B. `Elliptical` = Crosstrainer), Zieldauer 1–180 min und optionaler Intensitätshinweis (höchstens 200 Zeichen); höchstens 10 Blöcke je Plan. Migration `AddCardioBlocks`.
- `TrainingPlanValues` erhält das optionale Feld `cardioBlocks`, der Plan-Snapshot liefert es immer. `null` lässt gespeicherte Blöcke unverändert (ältere Apps), eine leere Liste löscht, eine Liste ersetzt. Kein Protokoll-Bump.
- Neue Kindtabelle `training.workout_cardio_blocks`: Beim Start aus einem Plan kopiert die App die Blöcke ins Training, jeweils mit einem Merker `completed` für „von Hand erledigt“. `WorkoutValues.cardioBlocks` folgt derselben `null`-Regel.
- Ein Block gilt als erledigt, wenn er von Hand abgehakt ist oder am lokalen Tag des Trainings eine Cardio-Einheit derselben Sportart existiert (in Gainer aufgezeichnet oder aus Apple Health übernommen). Das wird berechnet, nicht gespeichert; App und Server rechnen gleich (Fixture `contracts/fixtures/cardio-block-completion.v1.json`).
- Cardio-Blöcke sind keine Sätze und fließen wie „Dehnen & Mobilität“ nicht in Sätze, Volumen, Rekorde oder Statistik ein.
- App: Modelle, Codec, Dreiwege-Merge (Blockliste als ein Wert), Abschnitt „Cardio“ im Planeditor mit Sheet zum Anlegen und Bearbeiten, Karten „Cardio vorher“ und „Cardio danach“ im Trainingsscreen mit Haken. Duplizieren und „Als Plan speichern“ übernehmen die Blöcke.
- MCP: `get_training_plan` und `list_training_plans` liefern `cardioBlocks`, `save_training_plan` nimmt sie an (ersetzt die Liste, ohne Argument bleiben sie), `get_workout` liefert die Blöcke des Trainings mit „erledigt“ und Grund. Skills nennen strukturierte Cardio-Blöcke statt Freitext.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-plans`: Cardio-Blöcke im Plan, beim Start, Duplizieren und Speichern als Plan.
- `training-session`: Cardio-Blöcke im Training, Abhaken von Hand und automatisch.
- `training-statistics`: neue Anforderung „Cardio-Blöcke ohne Wirkung auf Kennzahlen“.
- `offline-sync`: neue Anforderung „Cardio-Blöcke zusammenführen“ (Blockliste als ein Wert).
- `ai-connector`: Cardio-Blöcke in `get_training_plan`, `save_training_plan` und `get_workout`.

## Impact

Backend: `TrainingPlan.cs`, `TrainingPlanMutations`, `TrainingPlanValidation`, `Workout.cs`, `WorkoutMutations`, `WorkoutValidation`, neue `CardioBlocks.cs`, `AppDbContext`, Migration, Plan- und Workout-Handler, Snapshots, Queries, Kontolöschung, MCP-Tools und Skills. App: `training_plan_model.dart`, `workout_model.dart`, Validierung, `workout_rules.dart`, `sync_payload_codec.dart`, `three_way_merge.dart`, Repository, Planeditor, Trainingsscreen. Bestehende Pläne behalten ihre Notizen; die Migration legt nur leere Tabellen an und wandelt keinen Freitext um.
