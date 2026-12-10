## ADDED Requirements

### Requirement: Cardio über MCP nachtragen

Mit Schreibrecht SHALL `log_cardio_session` eine beendete Cardio-Einheit mit `source` `manual` und dem Namen der verbundenen App als `sourceName` anlegen: Sportart, Tag (heute bis 30 Tage zurück), Startzeit, Dauer (1–1440 min, Ende nicht in der Zukunft), optional Distanz, Energie, Ø-Puls und Notiz. Überschneidet sie sich zu mindestens 50 % der kürzeren Dauer mit einer gespeicherten Einheit, MUST das Tool ablehnen, die vorhandene nennen und auf `update_cardio_session` verweisen.

#### Scenario: Lauf nachtragen
- **GIVEN** Nutzer A hat gestern um 18:00 keine Cardio-Einheit, Nutzer B hat eigene Einheiten
- **WHEN** die verbundene App von Nutzer A `log_cardio_session` mit Laufen, gestern, 18:00, 30 min und 5 km aufruft
- **THEN** gibt es genau eine neue Einheit mit `source` `manual`, leerer Pulsreihe und dem App-Namen als `sourceName`, das Ergebnis hat die Form von `get_cardio_session`
- **AND** Nutzer B sieht sie in `list_cardio_sessions` nicht

#### Scenario: Wiederholter Aufruf
- **GIVEN** die verbundene App hat gerade den Lauf von gestern 18:00 nachgetragen
- **WHEN** sie denselben Aufruf innerhalb von 2 Minuten wiederholt
- **THEN** liefert das Tool `AlreadyDone` und es bleibt bei einer Einheit

#### Scenario: Überschneidung mit vorhandener Einheit
- **GIVEN** eine aus Apple Health importierte Laufeinheit von gestern 18:00 bis 18:30
- **WHEN** die App eine Einheit von 18:15 bis 18:45 nachträgt (50 % der kürzeren Dauer gemeinsam)
- **THEN** lehnt das Tool ab, nennt Sportart, Start, Dauer und Herkunft der vorhandenen Einheit und verweist auf `update_cardio_session`, und es entsteht keine Einheit
- **AND** eine Einheit von 18:18 bis 18:48 (40 % gemeinsam) legt es an

#### Scenario: Ungültige Werte
- **GIVEN** die verbundene App hat Schreibrecht
- **WHEN** sie eine unbekannte Sportart, 0 oder 1441 Minuten, einen Tag vor mehr als 30 Tagen, ein Ende in der Zukunft, 1001 km, 20 001 kcal oder Ø-Puls 251 sendet
- **THEN** lehnt das Tool mit einer Fehlermeldung ab und speichert nichts

#### Scenario: Ohne Schreibrecht
- **GIVEN** eine verbundene App ohne Schreibrecht
- **WHEN** sie die Tools auflistet
- **THEN** fehlt `log_cardio_session`

### Requirement: Energie beim Nachtragen über MCP

Mit `energyKcal` MUST die nachgetragene Einheit die Methode `manual` haben. Ohne Angabe MUST der Server die Energie mit `UnitEnergy` (#820) aus Sportart, Dauer, Distanz und dem Körpergewicht am Tag schätzen: `speed` bei Gehen oder Laufen im gültigen Tempobereich, sonst `met`; ein Ø-Puls allein ergibt keine Methode `heartRate`. Ohne Körpergewicht MUST Energie und Methode leer bleiben. Die Antwort nennt die Herkunft wie die App.

#### Scenario: Geschätzte Energie
- **GIVEN** Nutzer A hat einen Check-in mit 80 kg
- **WHEN** die App einen Lauf mit 5 km in 30 min (167 m/min) und eine Crosstrainer-Einheit ohne Energie nachträgt
- **THEN** hat der Lauf `energyMethod` `speed` und die Antwort nennt „aus Tempo geschätzt“, die Crosstrainer-Einheit `met` mit „aus Dauer und Gewicht geschätzt“

#### Scenario: Energie von Hand
- **GIVEN** Nutzer A hat einen Check-in mit Gewicht
- **WHEN** die App einen Lauf mit `energyKcal` 350 nachträgt
- **THEN** hat er 350 kcal mit `energyMethod` `manual`

#### Scenario: Ohne Körpergewicht
- **GIVEN** Nutzer A hat keinen Check-in mit Gewicht
- **WHEN** die App einen Lauf ohne Energie nachträgt
- **THEN** sind `energyKcal` und `energyMethod` leer, nicht 0

## MODIFIED Requirements

### Requirement: Herkunft in den Cardio-Tools

`list_cardio_sessions` und `get_cardio_session` MUST `source` (`healthKit` für aus Apple Health importierte, `manual` für über den Assistenten nachgetragene Einheiten, sonst leer) und `sourceName` liefern. Hat die Pulsreihe kein Signal, MUST der gespeicherte Ø-Puls der Einheit als `averageHeartRateBpm` erscheinen; ohne ihn bleibt der Wert leer.

#### Scenario: Importierte Einheit
- **GIVEN** eine aus Apple Health importierte Crosstrainer-Einheit der Apple Watch
- **WHEN** die App `list_cardio_sessions` aufruft
- **THEN** hat sie `source` `healthKit` und den Namen der Quelle

#### Scenario: Nachgetragene Einheit mit Ø-Puls
- **GIVEN** eine mit `averageHeartRateBpm` 140 nachgetragene Laufeinheit ohne Pulsreihe
- **WHEN** die App `list_cardio_sessions` und `get_cardio_session` aufruft
- **THEN** hat die Einheit `source` `manual`, den App-Namen als `sourceName` und in beiden Ergebnissen `averageHeartRateBpm` 140

### Requirement: Keine Doppeleinträge durch Wiederholung

Ein anhängendes Schreib-Tool (`log_food`, `apply_day_template`, `log_water` mit Zugabe, `log_workout`, `log_cardio_session`, `shift_training_schedule`, `save_training_plan` beim Anlegen, `save_saved_food` beim Anlegen, `submit_feedback`) SHALL bei einem gleichen Aufruf derselben verbundenen App innerhalb von 2 Minuten das vorhandene Ergebnis mit dem Status `AlreadyDone` liefern, ohne erneut zu schreiben. Mit `again` MUST es trotzdem schreiben, sofern das Tool `again` anbietet.

#### Scenario: Wiederholter Aufruf
- **GIVEN** die verbundene App hat gerade `log_water` mit 250 ml für heute aufgerufen
- **WHEN** sie denselben Aufruf nach einer Zeitüberschreitung wiederholt
- **THEN** stehen weiterhin nur 250 ml mehr am Tag und das Ergebnis trägt `AlreadyDone`
- **AND** mit `again` kommen weitere 250 ml hinzu

#### Scenario: Training doppelt gesendet
- **GIVEN** die verbundene App hat gerade das Training von gestern 18:00 Uhr mit `log_workout` eingetragen
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es das Training nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Plan doppelt angelegt
- **GIVEN** die verbundene App hat gerade den Plan „Push“ mit `save_training_plan` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Push“ nur einmal und das Ergebnis trägt `AlreadyDone` mit derselben Plan-ID

#### Scenario: Feedback doppelt bestätigt
- **GIVEN** die verbundene App hat gerade `submit_feedback` mit Token bestätigt
- **WHEN** sie denselben Aufruf mit demselben Token innerhalb von 2 Minuten wiederholt
- **THEN** gibt es das Feedback nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Cardio mit again wiederholt
- **GIVEN** die verbundene App hat gerade eine Einheit von gestern 18:18 nachgetragen
- **WHEN** sie denselben Aufruf mit `again` wiederholt
- **THEN** lehnt das Tool ihn als Überschneidung mit der eben nachgetragenen Einheit ab, weil `again` nur die Wiederholungsprüfung überspringt, und es bleibt bei einer Einheit

#### Scenario: Lebensmittel doppelt gespeichert
- **GIVEN** die verbundene App hat gerade das eigene Lebensmittel „Müsli“ mit `save_saved_food` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Müsli“ nur einmal und das Ergebnis trägt `AlreadyDone`

### Requirement: Strava-Stand einer Cardio-Einheit über MCP

`get_cardio_session` SHALL wie die Detailansicht der App den Strava-Stand der Einheit als `strava` mit `status` (`Pending`, `Processing`, `Completed`, `Failed`) und `activityId` liefern, bei `Failed` zusätzlich den Grund als `errorCode`. Ohne Strava-Verbindung oder ohne angestoßenen Export MUST `strava` null sein. `list_cardio_sessions` liefert das Feld nicht. Exporte anderer Nutzer MUST NOT erscheinen.

#### Scenario: Stand nach dem Senden
- **GIVEN** Nutzer A hat eine Einheit mit `send_cardio_session_to_strava` gesendet
- **WHEN** die verbundene App `get_cardio_session` vor dem Upload, während Strava ihn verarbeitet, und danach aufruft
- **THEN** ist `strava.status` zuerst `Pending`, dann `Processing` und danach `Completed` mit `activityId`

#### Scenario: Fehlgeschlagener Export
- **GIVEN** Strava hat die Datei eines Exports von Nutzer A abgelehnt
- **WHEN** die verbundene App `get_cardio_session` dafür aufruft
- **THEN** ist `strava.status` `Failed` mit `errorCode` `strava_upload_error`
- **AND** hat Strava das Anlegen einer nachgetragenen Einheit nicht bestätigt, lautet der `errorCode` `strava_unconfirmed`

#### Scenario: Ohne Verbindung
- **GIVEN** Nutzer B hat Strava nicht verbunden
- **WHEN** die verbundene App von Nutzer B `get_cardio_session` für eine eigene Einheit aufruft
- **THEN** ist `strava` null

### Requirement: Einzeln an Strava senden über MCP

Mit Schreibrecht SHALL `send_cardio_session_to_strava` eine eigene, aufgezeichnete oder nachgetragene Cardio-Einheit wie „An Strava senden“ der App anstoßen, unabhängig vom Schalter der Art. Der Versand MUST bestätigt werden („Bestätigung vor Ändern und Löschen“). Wie in der App MUST nur eine Einheit ohne Export oder mit fehlgeschlagenem gesendet werden, sonst endet der Aufruf als `Unchanged`. Fremde Einheiten MUST wie unbekannte gelten. Fehler MUST eigene Meldungen ohne Strava-Texte sein.

#### Scenario: Senden mit Bestätigung
- **GIVEN** Nutzer A hat Strava verbunden und eine in Gainer aufgezeichnete Cardio-Einheit ohne Export
- **WHEN** die verbundene App mit Schreibrecht `send_cardio_session_to_strava` ohne Token aufruft
- **THEN** liefert das Tool eine Vorschau mit Sportart, Tag, Uhrzeit und Dauer, dem Hinweis auf den Drittanbieter und einem Bestätigungstoken und legt keinen Export an
- **AND** der Aufruf mit Token legt genau einen Export `Pending` an, und ein zweiter Aufruf mit demselben Token liefert `Unchanged` mit `Pending` und legt keinen zweiten an

#### Scenario: Importierte Einheit
- **GIVEN** Nutzer A hat eine aus Apple Health importierte Cardio-Einheit
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** meldet das Tool, dass das aufzeichnende Gerät sie selbst an Strava sendet, ohne Token und ohne Export

#### Scenario: Schon gesendet oder unterwegs
- **GIVEN** der Export einer Einheit von Nutzer A ist `Pending`, `Processing` oder `Completed` mit Aktivitäts-ID
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** liefert das Tool `Unchanged` mit dem Stand, bei `Completed` mit der Aktivitäts-ID, ohne Token und ohne weiteren Upload

#### Scenario: Fehlgeschlagener Export
- **GIVEN** der Export einer Einheit von Nutzer A ist `Failed`
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** verlangt das Tool eine Bestätigung und ändert den Export nicht
- **AND** der Aufruf mit Token setzt denselben Export wie die App auf `Pending` zurück, ohne einen zweiten anzulegen
- **AND** hat Strava das Anlegen einer nachgetragenen Einheit nicht bestätigt (`strava_unconfirmed`), bittet die Vorschau, zuerst in Strava nachzusehen, ob die Aktivität schon da ist

#### Scenario: Ohne Verbindung
- **GIVEN** der Server ist für Strava eingerichtet, aber Nutzer A hat Strava nicht verbunden oder muss es neu verbinden
- **WHEN** die verbundene App `send_cardio_session_to_strava` aufruft
- **THEN** meldet das Tool, dass der Nutzer Strava in der Gainer-App verbindet, und legt keinen Export an

#### Scenario: Strava auf dem Server nicht verfügbar
- **GIVEN** der Server ist für Strava nicht eingerichtet, und Nutzer A hat Strava verbunden oder nicht
- **WHEN** die verbundene App `send_cardio_session_to_strava` aufruft
- **THEN** meldet das Tool, dass Strava gerade nicht verfügbar ist und der Nutzer es in der Gainer-App prüfen kann, und legt keinen Export an

#### Scenario: Fremde Einheit und lesende Verbindung
- **GIVEN** Nutzer B hat eine Cardio-Einheit
- **WHEN** die verbundene App von Nutzer A `send_cardio_session_to_strava` mit dieser Einheit aufruft
- **THEN** meldet das Tool, dass die Einheit nicht gefunden wurde, und für Nutzer B entsteht kein Export
- **AND** eine nur lesend verbundene App findet das Tool nicht in `tools/list`
