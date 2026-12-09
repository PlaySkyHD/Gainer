## ADDED Requirements

### Requirement: Aktive Cardio-Dauer in der Statistik

Heatmap, Cardio-Fortschritt und Cardio-Kennzahlen MUST mit der aktiven Dauer einer Einheit rechnen: Ende minus Start abzüglich gespeicherter Pausen. App und Server MUST dieselbe Regel nach den Fixtures `training-heatmap.json` und `cardio-analysis.json` rechnen.

#### Scenario: Heatmap mit pausierter Einheit
- **GIVEN** an einem Tag eine Einheit von 25:00 Uhrzeit mit einer Pause von 2:20
- **WHEN** die Heatmap berechnet wird
- **THEN** zählt der Tag 1360 s Cardio
