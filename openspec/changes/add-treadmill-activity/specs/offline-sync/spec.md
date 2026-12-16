## ADDED Requirements

### Requirement: Laufband in Protokoll 20

`CardioSession`, `TrainingPlan` und `Workout` MUST Protokoll 20 verlangen, weil sie die Sportart `Treadmill` und `CardioSession` zusätzlich `inclinePercent` tragen. Pull, Registrierung und Push einer älteren App für ein Konto mit Cardio-Einheiten, Plänen oder Trainings MUST mit `upgrade_required` enden, ohne den Cursor zu überspringen und ohne offene Änderungen zu verlieren. Protokoll 20 MUST `Treadmill` und `inclinePercent` verlustfrei übertragen.

#### Scenario: App mit Protokoll 19
- **GIVEN** ein Konto mit einer Laufband-Einheit mit 2,0 % und einem Plan mit Cardio-Block „Laufband“
- **WHEN** eine App mit Protokoll 19 abruft, sich registriert oder eine Einheit sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, und der Cursor bleibt vor dem ersten nicht unterstützten Batch

#### Scenario: App mit Protokoll 20
- **GIVEN** dasselbe Konto
- **WHEN** eine App mit Protokoll 20 abruft und die Einheit unverändert wieder speichert
- **THEN** erhält sie `Treadmill` mit 2,0 % und den Block „Laufband“, und die Steigung bleibt erhalten
