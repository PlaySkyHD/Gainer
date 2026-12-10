## RENAMED Requirements

- FROM: `### Requirement: Importierte Einheiten nicht exportieren`
- TO: `### Requirement: Importierte und nachgetragene Einheiten nicht automatisch exportieren`

## MODIFIED Requirements

### Requirement: Importierte und nachgetragene Einheiten nicht automatisch exportieren

Cardio-Einheiten mit `source` `healthKit` MUST NOT nach Strava exportiert werden: Der Server reiht sie nicht ein, verwirft eine früher eingereihte, und ein Einzelversand antwortet mit `strava_resource_imported`. Die App MUST für sie keinen Strava-Versand anbieten. Einheiten mit `source` `manual` MUST der Server nicht automatisch einreihen; einzeln gesendet bleiben sie erlaubt.

#### Scenario: Workout der Uhr
- **GIVEN** eine aus Apple Health importierte Laufeinheit und eine verbundene Strava-Verbindung mit Cardio-Export
- **WHEN** der Export läuft
- **THEN** wird die Einheit nicht hochgeladen

#### Scenario: Nachgetragene Einheit
- **GIVEN** eine nachgetragene Laufeinheit und eine verbundene Strava-Verbindung mit Cardio-Export
- **WHEN** der Worker läuft
- **THEN** reiht er sie nicht ein, und die Detailansicht bietet „An Strava senden“ an

## ADDED Requirements

### Requirement: Nachgetragene Einheit als manuelle Aktivität senden

Wird eine Einheit mit `source` `manual` einzeln gesendet, MUST der Worker sie über Stravas „Create an Activity“ (`POST /activities`) mit `name`, `sport_type`, `start_date_local` (Ortszeit Europe/Berlin), `elapsed_time`, `distance` in Metern, `description` und bei Indoor-Arten `trainer` anlegen statt eine TCX-Datei hochzuladen, und die Aktivitäts-ID im Ledger speichern.

#### Scenario: Nachgetragenen Lauf senden
- **GIVEN** ein nachgetragener Lauf von gestern 18:00 über 30 min und 5 km mit Notiz „Locker“
- **WHEN** der Nutzer „An Strava senden“ tippt und der Worker läuft
- **THEN** legt er genau eine Aktivität mit `sport_type` `Run`, 1800 s, 5000 m, Beschreibung „Locker“ und Ortszeit 18:00 an, speichert ihre ID und lädt keine Datei hoch
- **AND** ein weiterer Lauf des Workers legt keine zweite an
