## ADDED Requirements

### Requirement: Was ist neu nach einem App-Update
Enthält der Build Release Notes, SHALL die App nach einem Update das Sheet „Neu in Gainer X.Y.Z“ mit den Abschnitten und Punkten genau einmal zeigen, sobald die Shell sichtbar ist. Die gesehene Version SHALL pro Installation gespeichert werden, bei jedem Schließen. Nach Neuinstallation mit Anmeldung SHALL sie still gespeichert werden. Während einer offenen Einladung SHALL das Sheet warten.

#### Scenario: Update mit gespeicherter älterer Version
- **GIVEN** gespeichert ist `0.2.0` und der Build enthält Notes für `0.3.0`
- **WHEN** die App mit angemeldetem Konto startet
- **THEN** erscheint das Sheet „Neu in Gainer 0.3.0“ mit den Abschnitten, und nach „Weiter“, Wischen, X oder Tippen auf den Hintergrund ist `0.3.0` gespeichert

#### Scenario: Update von einer Version ohne diese Funktion
- **GIVEN** nichts ist gespeichert und beim App-Start wird ein Konto wiederhergestellt (online oder offline)
- **WHEN** die Shell sichtbar wird
- **THEN** erscheint das Sheet

#### Scenario: Neuinstallation
- **GIVEN** nichts ist gespeichert und der Nutzer meldet sich in dieser Sitzung neu an
- **WHEN** die Shell sichtbar wird
- **THEN** erscheint kein Sheet, und die Notes-Version wird gespeichert

#### Scenario: Keine Notes oder bereits gesehen
- **GIVEN** der Build enthält keine oder ungültige Notes, oder die gespeicherte Version ist gleich oder neuer
- **WHEN** die App startet
- **THEN** erscheint kein Sheet, und bei fehlenden Notes wird nichts gespeichert

#### Scenario: App beendet bei offenem Sheet
- **GIVEN** das Sheet ist offen und noch nicht geschlossen
- **WHEN** die App beendet und neu gestartet wird
- **THEN** erscheint das Sheet erneut

#### Scenario: Einladung offen
- **GIVEN** ein Einladungslink wartet oder der Einladungsdialog ist sichtbar
- **WHEN** das Sheet erscheinen würde
- **THEN** wartet es, bis keine Einladung mehr offen ist, und erscheint nie gleichzeitig mit dem Einladungsdialog

#### Scenario: Kontowechsel
- **GIVEN** das Sheet wurde für `0.3.0` geschlossen
- **WHEN** sich der Nutzer abmeldet und mit einem anderen Konto anmeldet
- **THEN** erscheint es nicht erneut

#### Scenario: Barrierefreiheit und große Schrift
- **GIVEN** VoiceOver ist aktiv oder die größte Textgröße eingestellt
- **WHEN** das Sheet erscheint
- **THEN** sind Titel und Abschnittstitel Überschriften, jeder Punkt ist ein eigenes Element ohne Aufzählungszeichen, der Inhalt scrollt ohne Abschneiden, und „Weiter“ bleibt erreichbar
