## ADDED Requirements

### Requirement: Bisheriges Mindestprotokoll in den Hauptspecs
Steigt das Mindestprotokoll eines bestehenden Typs, SHALL die Sync-Instructions vor dem Archivieren eine Suche in den Hauptspecs nach dessen bisheriger Nummer und Konstante verlangen und den Befehl nennen. Jede Anforderung, die diese Angabe für den Typ trägt, SHALL als MODIFIED mit der neuen Konstante in den Delta kommen, bei einer Nummer im Titel zusätzlich als RENAMED. Angaben zu anderen Typen SHALL unverändert bleiben.

#### Scenario: Bisherige Nummer
- **GIVEN** ein Change hebt das Mindestprotokoll des Rhythmus von 11 auf 23, und `offline-sync` nennt „`TrainingSchedule` 11“
- **WHEN** der Agent vor dem Archivieren die Sync-Instructions liest
- **THEN** findet er die Stelle mit dem Befehl und nimmt die Anforderung als MODIFIED mit der neuen Konstante in den Delta auf

#### Scenario: Konstante gilt für mehrere Typen
- **GIVEN** eine Anforderung nennt `SyncProtocol.TreadmillVersion` für `CardioSession`, `TrainingPlan` und `Workout`, und ein Change hebt nur das Mindestprotokoll von `Workout`
- **WHEN** der Agent die Anforderung anpasst
- **THEN** ändert er nur die Angabe für `Workout`
