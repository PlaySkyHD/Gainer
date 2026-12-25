# strava-export Specification

## Purpose
Der Server exportiert beendete Cardio-Einheiten und auf Wunsch Krafttrainings nach Strava. Die Verbindung läuft über OAuth; Tokens bleiben verschlüsselt auf dem Server.

## Requirements

### Requirement: Strava-Konto verbinden

Die App SHALL unter „Mehr → Strava“ eine Verbindung per Strava-OAuth anbieten. Der Server MUST den Code selbst tauschen, Tokens verschlüsselt speichern und MUST NOT Tokens oder Client-Secret an die App geben. Der `state` MUST an den Nutzer gebunden, höchstens 10 Minuten gültig und nur einmal verwendbar sein.

#### Scenario: Verbinden
- **GIVEN** ein angemeldeter Nutzer ohne Strava-Verbindung
- **WHEN** er „Mit Strava verbinden“ tippt und in Strava zustimmt
- **THEN** zeigt der Screen „Verbunden als <Name>“, „Cardio-Einheiten“ ist an und „Krafttraining“ aus

#### Scenario: Zustimmung ohne Schreibrecht
- **GIVEN** der Nutzer entfernt in Strava das Recht zum Hochladen
- **WHEN** Strava auf den Callback leitet
- **THEN** speichert der Server keine Verbindung und die App meldet „Gainer braucht das Recht, Aktivitäten hochzuladen.“

#### Scenario: Fremder oder alter State
- **GIVEN** ein `state` eines anderen Nutzers, ein abgelaufener oder ein bereits benutzter
- **WHEN** der Callback ihn erhält
- **THEN** speichert der Server nichts und leitet mit `result=failed` weiter

#### Scenario: Nicht eingerichtet
- **GIVEN** der Server hat keine Strava-Konfiguration
- **WHEN** der Nutzer „Strava“ öffnet
- **THEN** ist „Mit Strava verbinden“ nicht verfügbar und der Grund wird genannt

### Requirement: Arten einstellbar exportieren

Der Server SHALL beendete Einheiten nur für eingeschaltete Arten exportieren. Cardio MUST standardmäßig an, Krafttraining standardmäßig aus sein. Das Einschalten MUST NOT ältere Einheiten exportieren.

#### Scenario: Cardio automatisch
- **GIVEN** Cardio ist an
- **WHEN** eine Cardio-Einheit synchronisiert wird und 2 Minuten unverändert bleibt
- **THEN** lädt der Server sie als TCX mit Pulskurve hoch und speichert die Strava-Aktivitäts-Id

#### Scenario: Krafttraining aus
- **GIVEN** Krafttraining ist aus
- **WHEN** ein Workout beendet und synchronisiert wird
- **THEN** sendet der Server nichts an Strava

#### Scenario: Krafttraining eingeschaltet
- **GIVEN** zwei Workouts von gestern und Krafttraining wird heute eingeschaltet
- **WHEN** heute ein Workout endet
- **THEN** exportiert der Server nur das heutige Workout als „Weight Training“

### Requirement: Kein doppelter Export

Der Server MUST je Einheit und Strava-Athlet höchstens eine Aktivität anlegen. Wiederholungen nach Fehlern MUST denselben Ledger-Eintrag nutzen.

#### Scenario: Strava meldet Duplikat
- **GIVEN** ein Upload, den Strava als „duplicate of activity 42“ ablehnt
- **WHEN** der Worker den Upload prüft
- **THEN** gilt der Export mit Aktivität 42 als erledigt

#### Scenario: Erneuter Durchlauf
- **GIVEN** eine erledigte Einheit
- **WHEN** der Worker erneut läuft
- **THEN** sendet er sie nicht noch einmal

### Requirement: Fehler und Wiederholung

Bei vorübergehenden Fehlern SHALL der Server mit Backoff höchstens sechs Versuche unternehmen (einschließlich des ersten) und danach `Failed` speichern. Lehnt Strava den Zugriff ab, MUST der Server die Verbindung als „erneut verbinden“ markieren und keine weiteren Exporte versuchen.

#### Scenario: Strava nicht erreichbar
- **GIVEN** Strava antwortet mit 503
- **WHEN** der Worker sendet
- **THEN** bleibt der Eintrag `Pending` mit späterem nächsten Versuch

#### Scenario: Zugriff in Strava widerrufen
- **GIVEN** der Nutzer hat Gainer in Strava entfernt
- **WHEN** der Token-Refresh abgelehnt wird
- **THEN** zeigt die App „Strava-Verbindung abgelaufen“ mit „Erneut verbinden“

### Requirement: Einzeln senden und Status

Die Cardio-Detailansicht SHALL den Strava-Stand einer synchronisierten Einheit zeigen und für nicht gesendete oder fehlgeschlagene Einheiten „An Strava senden“ anbieten, unabhängig vom Schalter der Art.

#### Scenario: Ältere Einheit senden
- **GIVEN** eine Cardio-Einheit von vor der Verbindung
- **WHEN** der Nutzer „An Strava senden“ tippt
- **THEN** zeigt die Zeile „Wird gesendet“ und nach dem Upload „Gesendet“

#### Scenario: Offline
- **GIVEN** keine Verbindung zum Server
- **WHEN** der Nutzer die Detailansicht öffnet
- **THEN** erscheint keine Strava-Aktion

### Requirement: Nutzerisolation und Trennen

Status, Einstellungen und Exporte MUST nur dem eigenen Konto gehören. „Verbindung trennen“ SHALL den Zugriff bei Strava widerrufen (best effort) und die Tokens löschen.

#### Scenario: Fremder Export
- **GIVEN** Nutzer A und B, B hat eine Cardio-Einheit
- **WHEN** A einen Export mit der Id von B anfordert
- **THEN** antwortet der Server 404 und legt nichts an

#### Scenario: Trennen
- **GIVEN** eine verbundene Strava-Verbindung
- **WHEN** der Nutzer „Verbindung trennen“ bestätigt
- **THEN** sind die Tokens gelöscht und der Worker exportiert nichts mehr

### Requirement: Strava-Verbindung mit Rückmeldung

„Verbindung trennen“ SHALL rot sein. Erfolgreiches Verbinden und Trennen SHALL kurz bestätigt werden (Haptik und VoiceOver-Ansage). Ist Strava auf dem Server nicht eingerichtet oder das Gerät offline, MUST „Mit Strava verbinden“ sichtbar deaktiviert sein und die Fußnote den Grund nennen. Ein Ladefehler beim Öffnen SHALL ohne Fehler-Haptik angesagt werden.

#### Scenario: Strava getrennt
- **GIVEN** ein mit Strava verbundenes Konto
- **WHEN** der Nutzer „Verbindung trennen“ tippt und die rote Rückfrage bestätigt
- **THEN** wird getrennt und „Strava getrennt“ bestätigt

#### Scenario: Strava nicht eingerichtet
- **GIVEN** Strava ist auf dem Server nicht eingerichtet
- **WHEN** der Nutzer den Strava-Screen öffnet
- **THEN** ist „Mit Strava verbinden“ blass und für VoiceOver deaktiviert

### Requirement: Sportart beim Strava-Export

Der Server SHALL eine Cardio-Einheit mit dem Label ihrer Sportart als Namen (sofern keine Vorlage genannt ist), dem `sport_type` der Sportart (Laufen und Laufband `Run`, Gehen `Walk`, Wandern `Hike`, Rad draußen `Ride`, Rudergerät `Rowing`, Crosstrainer `Elliptical`, Ski-Ergometer `NordicSki`, Stepper `StairStepper`) und `trainer` nur bei Indoor-Arten hochladen. Rad-Ergometer-Einheiten MUST wie bisher ohne nachträglichen `sport_type` hochgeladen werden.

#### Scenario: Laufeinheit
- **GIVEN** eine freie Laufeinheit
- **WHEN** der Worker sie exportiert
- **THEN** heißt die Aktivität „Laufen“, ist keine Trainer-Aktivität und bekommt `sport_type` „Run“

#### Scenario: Ski-Ergometer
- **GIVEN** eine Einheit auf dem Ski-Ergometer
- **WHEN** der Worker sie exportiert
- **THEN** ist sie eine Trainer-Aktivität mit `sport_type` „NordicSki“

#### Scenario: Wanderung und Radtour
- **GIVEN** eine Einheit „Wandern“ und eine Einheit „Rad draußen“
- **WHEN** der Worker sie exportiert
- **THEN** heißen sie „Wandern“ und „Rad draußen“, sind keine Trainer-Aktivitäten und bekommen `sport_type` „Hike“ bzw. „Ride“, die TCX-Sportart `Other` bzw. `Biking`

#### Scenario: Laufband
- **GIVEN** eine freie Einheit auf dem Laufband
- **WHEN** der Worker sie exportiert
- **THEN** heißt die Aktivität „Laufband“, ist eine Trainer-Aktivität mit `sport_type` „Run“ und TCX-Sportart `Running`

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

### Requirement: Strava mit GPS

Hat eine Einheit eine Strecke, MUST der TCX-Upload je Trackpoint Zeit, `Position`, `AltitudeMeters` (falls vorhanden), die Distanz aus der Strecke und den Puls in der Reihenfolge der Garmin-XSD enthalten; zwischen Segmenten zählt keine Distanz. Liegt die Strecke noch nicht auf dem Server, MUST der Export bis 7 Tage nach Ende warten und danach ohne GPS hochladen.

#### Scenario: Lauf mit Strecke
- **GIVEN** ein Lauf mit hochgeladener Strecke und Strava-Export für Cardio
- **WHEN** der Worker ihn exportiert
- **THEN** enthält die TCX-Datei je Trackpoint `Time`, `Position`, `AltitudeMeters`, `DistanceMeters` und `HeartRateBpm` in dieser Reihenfolge

#### Scenario: Strecke fehlt noch
- **GIVEN** ein Lauf mit `trackRecorded`, dessen Strecke noch nicht hochgeladen ist, vor 2 Tagen beendet
- **WHEN** der Worker die Warteschlange abarbeitet
- **THEN** wartet der Export, und nach dem Upload der Strecke geht er mit GPS hinaus

#### Scenario: Strecke kommt nie
- **GIVEN** ein Lauf mit `trackRecorded` ohne Strecke, vor 8 Tagen beendet
- **WHEN** der Worker die Warteschlange abarbeitet
- **THEN** lädt er den Lauf ohne GPS hoch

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

### Requirement: Zeit- und Streckensätze im Strava-Text

Der Beschreibungstext eines Krafttrainings SHALL Sätze auf Zeit und Strecke mit ihren Einheiten nennen und gleiche aufeinanderfolgende Sätze zusammenfassen.

#### Scenario: Drei gleiche Haltezeiten
- **GIVEN** ein Training mit drei Sätzen Unterarmstütz zu je 45 Sekunden
- **WHEN** es zu Strava gesendet wird
- **THEN** enthält der Text für den Unterarmstütz „3 × 45 s“
