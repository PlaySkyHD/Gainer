## ADDED Requirements

### Requirement: Laufband im Sync

`CardioSession`, `TrainingPlan` und `Workout` MUST `SyncProtocol.TreadmillVersion` verlangen, weil sie die Sportart `Treadmill` und `CardioSession` zusätzlich `inclinePercent` tragen. Pull, Registrierung und Push einer älteren App für ein Konto mit Cardio-Einheiten, Plänen oder Trainings MUST mit `upgrade_required` enden, ohne den Cursor zu überspringen und ohne offene Änderungen zu verlieren. Diese Version MUST `Treadmill` und `inclinePercent` verlustfrei übertragen.

#### Scenario: Ältere App
- **GIVEN** ein Konto mit einer Laufband-Einheit mit 2,0 % und einem Plan mit Cardio-Block „Laufband“
- **WHEN** eine App mit `TreadmillVersion` − 1 abruft, sich registriert oder eine Einheit sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, und der Cursor bleibt vor dem ersten nicht unterstützten Batch

#### Scenario: Aktuelle App
- **GIVEN** dasselbe Konto
- **WHEN** eine App mit `TreadmillVersion` abruft und die Einheit unverändert wieder speichert
- **THEN** erhält sie `Treadmill` mit 2,0 % und den Block „Laufband“, und die Steigung bleibt erhalten
