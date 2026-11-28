# Proposal

## Why

Bei etwa 15 eigenen Übungen des Betreibers sind Haupt- und Hilfsmuskeln falsch. Es gibt keinen Datenbankzugang, und der MCP-Server liest nur. Ein direktes SQL-`UPDATE` wäre falsch: Es umgeht die Änderungserfassung (`IChangeCollector`) und den Änderungsfeed. Die Geräte erhielten die Korrektur nie und könnten sie mit ihrem alten Stand überschreiben.

## What Changes

- Neuer einmaliger Befehl `--apply-exercise-muscles` im API-Image nach dem Muster von `--provision-account-operator`. Er liest JSON (`email`, `apply`, `changes` mit `name`, `primary`, `secondary`) aus `GAINER_EXERCISE_MUSCLE_FIX` oder von der Standardeingabe.
- Treffer nur unter den eigenen, nicht archivierten Übungen des Kontos, Name exakt nach Trimmen und ohne Groß-/Kleinschreibung. Schlüssel prüft `MuscleKeys.Validate`.
- Jede Änderung läuft durch `CustomExerciseMutationHandler.UpdateAsync` mit Änderungserfassung wie ein Sync-Push `updateCustomExercise`. Alle Änderungen landen in einer Transaktion als ein Batch im Änderungsfeed, ohne Ursprungs-Mutation. Das Schreiben des Batches teilen sich Sync-Push und Korrektur (`SyncChangeFeedWriter`).
- Ohne `apply` Probelauf auf demselben Weg (Handler, Sperre, Übergabeprüfung, Batch) mit Rollback. Ausgabe je Änderung nach Index (`matched`, `unchanged`, `unmatched`, `ambiguous`, `invalid`, `rejected`, alte und neue Schlüssel). E-Mail und Übungsnamen erscheinen nie, weil die Workflow-Logs öffentlich sind.
- Nur das eigene Betreiberkonto (Rolle `AccountOperator`). Die Ausnahme von der Regel „Nutzer nur aus der Sitzung“ steht in `security.instructions.md` und in der Anforderung „Ausnahme für das Betreiberkonto“.
- Workflow `admin-exercise-muscles.yml` (nur `workflow_dispatch` auf `main`, Eingabe `apply`) führt den Befehl per SSH im laufenden API-Container aus. Die Nutzlast kommt aus dem Repository-Secret `EXERCISE_MUSCLE_FIX` und geht über die Standardeingabe in den Container. E-Mail und Namen werden maskiert; der Lauf bricht ab, solange ein Deployment wartet oder läuft.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: neue Anforderungen „Muskeln eigener Übungen betrieblich korrigieren“ und „Ausnahme für das Betreiberkonto“.

## Impact

Neu: `ExerciseMuscleCorrections` (Core), `ExerciseMuscleCorrector`, `SyncChangeFeedWriter` (Infrastructure), `ExerciseMuscleCorrection` und `ExerciseMuscleCorrectionRunner` (Api), `.github/workflows/admin-exercise-muscles.yml`, Abschnitt im `deploy/RUNBOOK.md`. Geändert: `SyncMutationProcessor` schreibt den Batch über `SyncChangeFeedWriter`, `Program.cs`. Kein neuer Endpunkt, keine Migration, keine Änderung am Sync-Protokoll oder am OpenAPI-Vertrag.

Das Limit von 100 Änderungen je Batch steht einmal in `SyncChangeBatchLimits`.
