## ADDED Requirements

### Requirement: Cardio-Einheiten über MCP ändern und löschen

Mit Schreibrecht SHALL `update_cardio_session` Distanz, Ø-Leistung, Energie und Notiz einer eigenen Cardio-Einheit wie die Detailansicht der App ändern, mit denselben Grenzen; ausgelassene Werte bleiben, `clear` leert sie. Eine Ø-Leistung MUST bei Sportarten ohne Leistung ein Tool-Fehler sein. `delete_cardio_session` SHALL eine eigene Einheit löschen. Beide MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen; fremde Einheiten MUST wie unbekannte gelten.

#### Scenario: Wert ändern mit Bestätigung
- **GIVEN** Nutzer A hat eine aus Apple Health importierte Laufeinheit mit Pulsreihe, Phasen, Pause und der Notiz „Locker“, und der Client unterstützt kein MRTR
- **WHEN** die verbundene App `update_cardio_session` mit `distanceKm` 6 ohne Token aufruft
- **THEN** bleibt die Einheit unverändert, und das Ergebnis nennt eine Vorschau mit Sportart, Datum, Startzeit und der Distanz alt → neu sowie ein Bestätigungstoken
- **AND** der Aufruf mit denselben Argumenten und dem Token speichert 6 km, und `get_cardio_session` zeigt danach 6 km mit unveränderter Pulsreihe, Herkunft, Phasen, Pause und Notiz

#### Scenario: Wert leeren
- **GIVEN** die Einheit von Nutzer A hat die Notiz „Locker“
- **WHEN** die verbundene App `update_cardio_session` mit `clear` `["notes"]` aufruft und der Nutzer bestätigt
- **THEN** hat die Einheit keine Notiz
- **AND** ein weiterer Aufruf mit `clear` `["notes"]` oder mit einer leeren `notes` endet als `Unchanged` ohne Rückfrage

#### Scenario: Ø-Leistung bei Laufen abgelehnt
- **GIVEN** Nutzer A hat eine Laufeinheit
- **WHEN** die verbundene App `update_cardio_session` mit `averagePowerWatts` 200 oder mit `distanceKm` 1001 aufruft
- **THEN** ergibt der erste Aufruf den Tool-Fehler „Diese Sportart hat keine Ø-Leistung.“ und der zweite einen Tool-Fehler mit der Grenze 1000, ohne Token und ohne Änderung

#### Scenario: Löschen mit Bestätigung
- **GIVEN** Nutzer A hat eine aus Apple Health importierte Einheit
- **WHEN** die verbundene App `delete_cardio_session` ohne Token aufruft
- **THEN** bleibt die Einheit erhalten, und die Vorschau nennt Sportart, Datum, Startzeit und Dauer, dass sie aus Gainer verschwindet und nicht erneut importiert wird, und dass eine an Strava gesendete Aktivität dort bestehen bleibt
- **AND** der Aufruf mit dem Token löscht sie, `list_cardio_sessions` enthält sie nicht mehr, und der Änderungsfeed meldet die Löschung ohne Ursprungsmutation

#### Scenario: Fremde Einheit
- **GIVEN** Nutzer A hat eine Cardio-Einheit und für deren Änderung und Löschung je ein Bestätigungstoken erhalten
- **WHEN** die verbundene App von Nutzer B `update_cardio_session` oder `delete_cardio_session` mit der ID dieser Einheit aufruft, auch mit den Tokens von Nutzer A
- **THEN** meldet das Tool, dass die Einheit nicht gefunden wurde, und die Einheit von Nutzer A bleibt unverändert
- **AND** eine Verbindung ohne Schreibrecht sieht beide Tools nicht

### Requirement: Energie beim Ändern einer Cardio-Einheit über MCP

`update_cardio_session` MUST eine angegebene Energie mit Methode `manual` speichern; eine Energie gleich der gespeicherten MUST deren Methode behalten. `clear` mit `energyKcal` MUST die Schätzung wiederherstellen, ohne Körpergewicht fehlt die Energie. Nach jeder Änderung MUST der Server eine Schätzung wie die App neu rechnen (Sportart, aktive Dauer, Distanz, Ø-Leistung, Puls, Körperwerte am Starttag); `manual`, `watch` und `imported` bleiben.

#### Scenario: Energie von Hand
- **GIVEN** Nutzer A hat eine Laufeinheit mit geschätzter Energie
- **WHEN** die verbundene App `update_cardio_session` mit `energyKcal` 300 aufruft und der Nutzer bestätigt
- **THEN** liefert `get_cardio_session` 300 kcal mit `energyMethod` `manual`

#### Scenario: Schätzung wiederherstellen und neu rechnen
- **GIVEN** eine Laufeinheit von 30 Minuten ohne Distanz mit 300 kcal von Hand und ein Check-in von 80 kg ohne Profilangaben
- **WHEN** die verbundene App `update_cardio_session` mit `clear` `["energyKcal"]` aufruft und der Nutzer bestätigt
- **THEN** hat die Einheit 332 kcal mit Methode `met`
- **AND** nach `distanceKm` 6 mit Bestätigung hat sie 482 kcal mit Methode `speed`

#### Scenario: Ohne Körpergewicht
- **GIVEN** eine Einheit mit 300 kcal von Hand, an oder vor deren Starttag der Nutzer kein Check-in-Gewicht hat
- **WHEN** die verbundene App `update_cardio_session` mit `clear` `["energyKcal"]` aufruft und der Nutzer bestätigt
- **THEN** liefert `get_cardio_session` `energyKcal` und `energyMethod` als null, nicht als 0

#### Scenario: Energie der Uhr bleibt
- **GIVEN** eine Einheit mit 412 kcal und Methode `watch`
- **WHEN** die verbundene App ihre Distanz mit `update_cardio_session` ändert und der Nutzer bestätigt
- **THEN** bleibt die Energie bei 412 kcal mit Methode `watch`

## MODIFIED Requirements

### Requirement: Sportart in den Cardio-Tools

`list_cardio_sessions` und `get_cardio_session` SHALL je Einheit den Wire-Namen der Sportart (`activityType`) und ihr deutsches Label (`activityLabel`) liefern, z. B. `Rowing` und „Rudergerät“. Neue Cardio-Einheiten MUST weiterhin in der App oder über den Import aus Apple Health entstehen; Ändern und Löschen regelt „Cardio-Einheiten über MCP ändern und löschen“.

#### Scenario: Laufeinheit lesen
- **GIVEN** Nutzer A hat gestern eine Laufeinheit gespeichert
- **WHEN** die verbundene App `list_cardio_sessions` aufruft
- **THEN** enthält die Einheit `activityType` „Running“ und `activityLabel` „Laufen“
