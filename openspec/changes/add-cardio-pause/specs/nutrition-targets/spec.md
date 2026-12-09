## MODIFIED Requirements

### Requirement: Aktivitätsvorschläge für den Bedarfsrechner

Server und App MUST gleich aus den 28 lokalen Tagen bis einschließlich gestern vorschlagen: `dailyActivityLevel`, `avgSteps`, `stepDays`, `sessions` im Format des Rechners und `notes`. Workouts und Cardio-Einheiten gehören zum lokalen Tag ihres Beginns. Nur beendete Einheiten mit Ende nach Beginn zählen; die Dauer ist die Differenz der UTC-Zeitpunkte, bei Cardio-Einheiten abzüglich gespeicherter Pausen.

#### Scenario: Fensterränder

- **GIVEN** Trainings vor 29 und 28 Tagen, gestern und heute
- **WHEN** die Vorschläge am heutigen Tag berechnet werden
- **THEN** zählen nur das Training vor 28 Tagen und das von gestern

#### Scenario: Cardio mit Pause

- **GIVEN** gestern eine Einheit `Walking` von 25:00 Uhrzeit mit einer Pause von 2:20
- **WHEN** die Vorschläge berechnet werden
- **THEN** zählt sie mit 22:40 Minuten Dauer
