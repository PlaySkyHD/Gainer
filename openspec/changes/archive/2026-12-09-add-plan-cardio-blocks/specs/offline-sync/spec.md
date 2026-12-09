## ADDED Requirements

### Requirement: Cardio-Blöcke zusammenführen

Ab Protokoll 7 MUST die App die Cardio-Blöcke eines Plans oder Trainings beim Zusammenführen fremder Änderungen als einen Wert behandeln, wie die Mobilitätseinträge eines Trainings. Ändern beide Seiten sie verschieden, ist es ein Konflikt; ändert nur eine Seite sie, gilt ihr Stand.

#### Scenario: Cardio-Blöcke von beiden Seiten geändert
- **GIVEN** das Telefon hat offline die Zieldauer eines Cardio-Blocks im Plan „Push“ geändert, und der Assistent hat dort einen weiteren Cardio-Block angehängt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Plan in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Cardio-Blöcke nur fremd geändert
- **GIVEN** das Telefon hat den Plan „Push“ offline in „Push A“ umbenannt, und der Assistent hat einen Cardio-Block angehängt
- **WHEN** das Telefon synchronisiert
- **THEN** heißt der Plan „Push A“ und enthält den neuen Cardio-Block, ohne Konflikt
