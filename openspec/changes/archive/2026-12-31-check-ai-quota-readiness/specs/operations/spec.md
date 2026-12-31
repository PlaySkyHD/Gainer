# Spec Delta

## ADDED Requirements

### Requirement: Readiness prüft Grenzen der KI-Kontingente

`/health/ready` SHALL „nicht bereit“ melden, wenn für den Screenshot-Import (`TrainingImport`) oder den Muskelvorschlag (`MuscleSuggestion`) die Tagesgrenze je Nutzer nicht zwischen 1 und 1.000 oder die Zahl gleichzeitiger Anfragen nicht zwischen 1 und 32 liegt oder ein Wert nicht lesbar ist. Bei einem Wert außerhalb der Grenzen MUST die Meldung des Checks den Abschnitt nennen und MUST NOT den konfigurierten Wert enthalten. Ohne Konfiguration gelten die Vorgabewerte.

#### Scenario: Ungültiger Wert
- **GIVEN** `TrainingImport:DailyRequestsPerUser` steht auf 0
- **WHEN** der Deploy `/health/ready` abfragt
- **THEN** ist die Instanz nicht bereit, und die Meldung des Checks nennt `TrainingImport`

#### Scenario: Vorgabewerte
- **GIVEN** die Abschnitte `TrainingImport` und `MuscleSuggestion` fehlen in der Konfiguration
- **WHEN** der Deploy `/health/ready` abfragt
- **THEN** meldet der Check für die KI-Kontingente „bereit“
