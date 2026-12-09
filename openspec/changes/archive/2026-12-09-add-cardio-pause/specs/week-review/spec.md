## ADDED Requirements

### Requirement: Aktive Cardio-Dauer in der Rückschau

Die Cardio-Dauer der Woche (`totalMinutes`) und die Cardiominuten der Tage MUST die aktive Dauer der Einheiten sein: Ende minus Start abzüglich gespeicherter Pausen. App und Server MUST dieselbe Regel nach der Fixture `week-review.json` rechnen.

#### Scenario: Einheit mit Pause
- **GIVEN** in der Woche eine Einheit von 25:00 Uhrzeit mit einer Pause von 2:20
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** zählt die Einheit mit 22:40, also 23 Cardiominuten an ihrem Starttag
