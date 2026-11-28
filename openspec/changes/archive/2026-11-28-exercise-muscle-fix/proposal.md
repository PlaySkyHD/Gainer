# Proposal

## Why

Bei etwa 15 eigenen Übungen des Betreibers sind Haupt- und Hilfsmuskeln falsch. Es gibt keinen Datenbankzugang, und der MCP-Server liest nur. Ein direktes SQL-`UPDATE` wäre falsch: Es umgeht die Änderungserfassung (`IChangeCollector`) und den Änderungsfeed. Die Geräte erhielten die Korrektur nie und könnten sie mit ihrem alten Stand überschreiben.

## What Changes

- Neuer einmaliger Befehl `--apply-exercise-muscles` im API-Image nach dem Muster von `--provision-account-operator`. Er liest JSON (`email`, `apply`, `changes` mit `name`, `primary`, `secondary`) aus `GAINER_EXERCISE_MUSCLE_FIX` oder von der Standardeingabe.
- Treffer nur unter den eigenen, nicht archivierten Übungen des Kontos, Name exakt nach Trimmen und ohne Groß-/Kleinschreibung. Schlüssel prüft `MuscleKeys.Validate`.
- Jede Änderung läuft durch `CustomExerciseMutationHandler.UpdateAsync` mit Änderungserfassung wie ein Sync-Push `updateCustomExercise`. Alle Änderungen landen in einer Transaktion als ein Batch im Änderungsfeed, ohne Ursprungs-Mutation. Das Schreiben des Batches teilen sich Sync-Push und Korrektur (`SyncChangeFeedWriter`).
- Ohne `apply` nur Probelauf mit Ausgabe je Änderung (`matched`, `unchanged`, `unmatched`, `ambiguous`, `invalid`, alte und neue Schlüssel). Die E-Mail erscheint nie in der Ausgabe.
- Workflow `admin-exercise-muscles.yml` (nur `workflow_dispatch` auf `main`, Eingabe `apply`) führt den Befehl per SSH im laufenden API-Container aus. Die Nutzlast kommt aus dem Repository-Secret `EXERCISE_MUSCLE_FIX` und geht über die Standardeingabe in den Container.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: neue Anforderung „Muskeln eigener Übungen betrieblich korrigieren“.

## Impact

Neu: `ExerciseMuscleCorrections` (Core), `ExerciseMuscleCorrector`, `SyncChangeFeedWriter` (Infrastructure), `ExerciseMuscleCorrection` und `ExerciseMuscleCorrectionRunner` (Api), `.github/workflows/admin-exercise-muscles.yml`, Abschnitt im `deploy/RUNBOOK.md`. Geändert: `SyncMutationProcessor` schreibt den Batch über `SyncChangeFeedWriter`, `Program.cs`. Kein neuer Endpunkt, keine Migration, keine Änderung am Sync-Protokoll oder am OpenAPI-Vertrag.

Der Befehl ändert nur Übungen des Kontos, dessen E-Mail der Betreiber selbst als Secret hinterlegt. Zugriff auf den Server per SSH hat ohnehin nur der Betreiber.
