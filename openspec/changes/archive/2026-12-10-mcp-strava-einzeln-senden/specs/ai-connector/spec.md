## ADDED Requirements

### Requirement: Einzeln an Strava senden über MCP

Mit Schreibrecht SHALL `send_cardio_session_to_strava` eine eigene, in Gainer aufgezeichnete Cardio-Einheit wie „An Strava senden“ der App anstoßen, unabhängig vom Schalter der Art. Der Versand MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen. Wie in der App MUST nur eine Einheit ohne Export oder mit fehlgeschlagenem gesendet werden, sonst endet der Aufruf als `Unchanged`. Fremde Einheiten MUST wie unbekannte gelten. Fehler MUST eigene Meldungen ohne Strava-Texte sein.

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

### Requirement: Prüfreihenfolge beim Senden an Strava über MCP

Mit Schreibrecht SHALL `send_cardio_session_to_strava` in dieser Reihenfolge prüfen: Strava auf dem Server eingerichtet, Strava verbunden, Verbindung gültig (keine Neuverbindung nötig), Einheit gefunden, nicht importiert, Stand des Exports. Das Tool MUST die erste nicht erfüllte Bedingung melden; jedes Szenario zum Senden setzt die davor geprüften Bedingungen als erfüllt voraus.

#### Scenario: Neuverbindung vor Exportstand
- **GIVEN** der Server ist für Strava eingerichtet, Nutzer A muss Strava neu verbinden, und seine Einheit hat einen fehlgeschlagenen Export
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** meldet das Tool, dass der Nutzer Strava in der Gainer-App neu verbindet, ohne Token und ohne den Export zu ändern

### Requirement: Strava-Stand einer Cardio-Einheit über MCP

`get_cardio_session` SHALL wie die Detailansicht der App den Strava-Stand der Einheit als `strava` mit `status` (`Pending`, `Processing`, `Completed`, `Failed`) und `activityId` liefern. Ohne Strava-Verbindung oder ohne angestoßenen Export MUST `strava` null sein. `list_cardio_sessions` liefert das Feld nicht. Exporte anderer Nutzer MUST NOT erscheinen.

#### Scenario: Stand nach dem Senden
- **GIVEN** Nutzer A hat eine Einheit mit `send_cardio_session_to_strava` gesendet
- **WHEN** die verbundene App `get_cardio_session` vor dem Upload, während Strava ihn verarbeitet, und danach aufruft
- **THEN** ist `strava.status` zuerst `Pending`, dann `Processing` und danach `Completed` mit `activityId`

#### Scenario: Ohne Verbindung
- **GIVEN** Nutzer B hat Strava nicht verbunden
- **WHEN** die verbundene App von Nutzer B `get_cardio_session` für eine eigene Einheit aufruft
- **THEN** ist `strava` null
