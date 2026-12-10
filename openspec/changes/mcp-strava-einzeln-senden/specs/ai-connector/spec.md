## ADDED Requirements

### Requirement: Einzeln an Strava senden über MCP

Mit Schreibrecht SHALL `send_cardio_session_to_strava` eine eigene, in Gainer aufgezeichnete Cardio-Einheit wie „An Strava senden“ der App zum Export anstoßen, unabhängig vom Schalter der Art. Der Versand MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen; eine schon gesendete Einheit endet ohne Token als `Unchanged` mit Aktivitäts-ID. Fremde Einheiten MUST wie unbekannte gelten. Fehler MUST eigene Meldungen ohne Strava-Texte sein.

#### Scenario: Senden mit Bestätigung
- **GIVEN** Nutzer A hat Strava verbunden und eine in Gainer aufgezeichnete Cardio-Einheit ohne Export
- **WHEN** die verbundene App mit Schreibrecht `send_cardio_session_to_strava` ohne Token aufruft
- **THEN** liefert das Tool eine Vorschau mit Sportart, Tag, Uhrzeit und Dauer, dem Hinweis auf den Drittanbieter und einem Bestätigungstoken und legt keinen Export an
- **AND** der Aufruf mit Token legt genau einen Export `Pending` an, und ein zweiter bestätigter Aufruf legt keinen zweiten an

#### Scenario: Importierte Einheit
- **GIVEN** Nutzer A hat eine aus Apple Health importierte Cardio-Einheit
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** meldet das Tool, dass das aufzeichnende Gerät sie selbst an Strava sendet, ohne Token und ohne Export

#### Scenario: Schon gesendet
- **GIVEN** der Export einer Einheit von Nutzer A ist `Completed` mit Aktivitäts-ID
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** liefert das Tool `Unchanged` mit der Aktivitäts-ID und ohne Token

#### Scenario: Ohne Verbindung
- **GIVEN** Nutzer A hat Strava nicht verbunden oder muss es neu verbinden
- **WHEN** die verbundene App `send_cardio_session_to_strava` aufruft
- **THEN** meldet das Tool, dass der Nutzer Strava in der Gainer-App verbindet, und legt keinen Export an

#### Scenario: Fremde Einheit und lesende Verbindung
- **GIVEN** Nutzer B hat eine Cardio-Einheit
- **WHEN** die verbundene App von Nutzer A `send_cardio_session_to_strava` mit dieser Einheit aufruft
- **THEN** meldet das Tool, dass die Einheit nicht gefunden wurde, und für Nutzer B entsteht kein Export
- **AND** eine nur lesend verbundene App findet das Tool nicht in `tools/list`

### Requirement: Strava-Stand einer Cardio-Einheit über MCP

`get_cardio_session` SHALL wie die Detailansicht der App den Strava-Stand der Einheit als `strava` mit `status` (`Pending`, `Processing`, `Completed`, `Failed`) und `activityId` liefern. Ohne Strava-Verbindung oder ohne angestoßenen Export MUST `strava` null sein. `list_cardio_sessions` liefert das Feld nicht. Exporte anderer Nutzer MUST NOT erscheinen.

#### Scenario: Stand nach dem Senden
- **GIVEN** Nutzer A hat eine Einheit mit `send_cardio_session_to_strava` gesendet
- **WHEN** die verbundene App `get_cardio_session` aufruft, einmal vor und einmal nach dem erfolgreichen Upload
- **THEN** ist `strava.status` zuerst `Pending` und danach `Completed` mit `activityId`

#### Scenario: Ohne Verbindung
- **GIVEN** Nutzer B hat Strava nicht verbunden
- **WHEN** die verbundene App von Nutzer B `get_cardio_session` für eine eigene Einheit aufruft
- **THEN** ist `strava` null
