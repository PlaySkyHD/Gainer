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

Wird eine Einheit mit `source` `manual` einzeln gesendet, MUST der Worker sie über „Create an Activity“ (`POST /activities`) statt per TCX-Upload anlegen und die Aktivitäts-ID speichern. Da Strava dabei keine Dubletten erkennt, MUST er den Versuch vorher speichern. Nur eine Ablehnung (4xx) gilt als nicht angelegt und wird wie bisher behandelt; ohne Antwort, bei 5xx, 408 oder unlesbarer Erfolgsantwort endet der Eintrag ohne Wiederholung als `Failed` mit `strava_unconfirmed`.

#### Scenario: Nachgetragenen Lauf senden
- **GIVEN** ein nachgetragener Lauf von gestern 18:00 über 30 min und 5 km mit Notiz „Locker“
- **WHEN** der Nutzer „An Strava senden“ tippt und der Worker läuft
- **THEN** legt er genau eine Aktivität mit Namen, `sport_type` `Run`, `elapsed_time` 1800 s, `distance` 5000 m, Beschreibung „Locker“ und `start_date_local` 18:00 Ortszeit Europe/Berlin an, speichert ihre ID und lädt keine Datei hoch
- **AND** ein weiterer Lauf des Workers legt keine zweite an

#### Scenario: Keine Antwort von Strava
- **GIVEN** ein nachgetragener Lauf soll an Strava gehen, und Strava antwortet auf das Anlegen nicht innerhalb der Zeitgrenze, mit 502 oder mit einer Erfolgsantwort ohne lesbare ID
- **WHEN** der Worker läuft und später erneut läuft
- **THEN** ist der Eintrag `Failed` mit `strava_unconfirmed`, es gab genau einen Versuch, und die Detailansicht zeigt „Strava hat das Anlegen nicht bestätigt. Prüfe in Strava, ob die Aktivität schon da ist, bevor du erneut sendest.“ mit „Erneut an Strava senden“
- **AND** ein Eintrag, der nach einem Absturz ohne Aktivitäts-ID in `Processing` steht, endet ebenso ohne neuen Versuch
- **AND** sendet der Nutzer erneut, legt der Worker die Aktivität an

#### Scenario: Strava lehnt ab
- **GIVEN** ein nachgetragener Lauf soll an Strava gehen, und Strava antwortet auf das Anlegen mit 429
- **WHEN** der Worker läuft und nach der Pause erneut läuft
- **THEN** bleibt der Eintrag zunächst `Pending` und wird danach angelegt
