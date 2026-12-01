## ADDED Requirements

### Requirement: Importierte Einheiten nicht exportieren

Cardio-Einheiten mit `source` `healthKit` MUST NOT nach Strava exportiert werden: Der Server reiht sie nicht ein, verwirft eine früher eingereihte, und ein Einzelversand antwortet mit `strava_resource_imported`. Die App MUST für sie keinen Strava-Versand anbieten.

#### Scenario: Workout der Uhr
- **GIVEN** eine aus Apple Health importierte Laufeinheit und eine verbundene Strava-Verbindung mit Cardio-Export
- **WHEN** der Export läuft
- **THEN** wird die Einheit nicht hochgeladen
