# Spec Delta

## ADDED Requirements

### Requirement: Wochenrückschau in der Statistik

Das Segment Statistik des Trainings-Tabs SHALL oben die Zeile „Wochenrückschau“ mit dem Zeitraum der Vorwoche zeigen; Tippen MUST das Sheet „Wochenrückschau“ öffnen. Gibt es noch keine Woche mit Daten, MUST die Zeile fehlen. Die Wochenrückschau gehört zu den Kennzahlen, die App und Server gleich rechnen (Fixture `week-review.json`).

#### Scenario: Zeile öffnet das Sheet
- **GIVEN** die Vorwoche hat Daten
- **WHEN** der Nutzer im Statistik-Segment „Wochenrückschau“ tippt
- **THEN** öffnet sich das Sheet mit der Vorwoche

#### Scenario: Noch keine Daten
- **GIVEN** ein neues Konto ohne Einträge
- **WHEN** der Nutzer das Statistik-Segment öffnet
- **THEN** fehlt die Zeile „Wochenrückschau“
