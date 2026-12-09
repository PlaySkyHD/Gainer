## MODIFIED Requirements

### Requirement: Begrenzte Betreiberfunktionen

Das System MUST Admin-Funktionen auf Konten, Einladungen, Kontostatus, das Löschen deaktivierter Konten, die Admin-Rolle und die Sichtung von Feedback samt E-Mail des Absenders begrenzen und SHALL keine Anwendungsansicht, API, Export- oder Impersonation-Funktion zum Lesen fremder Fitnessdaten anbieten; Feedback gilt nicht als Fitnessdaten. Admin-Endpunkte MUST ein App-Token verlangen; Connector-Tokens erhalten keinen Zugriff, und der MCP-Server bietet kein Werkzeug für die Kontoverwaltung an.

#### Scenario: Betreiber verwaltet ein Konto

- **GIVEN** ein Admin ist für die Kontoverwaltung authentifiziert
- **WHEN** er ein Konto einlädt, deaktiviert, reaktiviert, löscht, zum Admin macht oder ihm die Admin-Rolle entzieht
- **THEN** kann er die notwendigen Identitätsdaten verwalten, ohne Fitnessdaten des Kontos zu erhalten

#### Scenario: Betreiber sichtet Feedback

- **GIVEN** ein Admin ist für die Kontoverwaltung authentifiziert und ein anderes Konto hat Feedback gesendet
- **WHEN** er die Feedback-Liste und ein Detail öffnet
- **THEN** sieht er Art, Bereich, Quelle, Client, Text und E-Mail des Absenders, aber keine Fitnessdaten des Kontos

#### Scenario: Betreiber fordert fremde Fitnessdaten an

- **GIVEN** ein Admin oder der Betreiber besitzt ein eigenes Nutzerkonto und der Betreiber technische Administrationsrechte außerhalb der Anwendung
- **WHEN** er über die Anwendung Fitnessdaten eines anderen Nutzers anfordert
- **THEN** gelten dieselben Isolationsregeln wie für jeden Nutzer und es werden keine fremden Fitnessdaten ausgegeben

#### Scenario: Assistent ruft die Kontoverwaltung auf

- **GIVEN** ein verbundener Assistent besitzt ein Connector-Token eines Admins
- **WHEN** er `GET /api/v1/account-operator/accounts` aufruft
- **THEN** antwortet die API mit 401 und gibt keine Kontodaten aus

### Requirement: Export der eigenen Sync-Daten

Das System SHALL dem angemeldeten Nutzer alle eigenen Daten als JSON-Datei bereitstellen: den aktuellen Stand jeder Sync-Ressource ohne gelöschte, im Abschnitt `userMemories` das Nutzergedächtnis und in `feedback` das eigene Feedback. Der Export MUST NOT Passwörter, Passkeys, Sessions, Tokens, Geräte oder Integrationszugänge enthalten. Die Datei SHALL Format-Kennzeichen, Schemaversion, Exportzeitpunkt und Server-Revision tragen. Der Endpunkt MUST pro Nutzer begrenzt sein.

#### Scenario: Vollständiger Export

- **GIVEN** ein Nutzer hat Trainings, Ernährungstage, Check-ins und Feedback, eine Ressource mehrfach geändert und eine gelöscht
- **WHEN** er den Export anfordert
- **THEN** enthält die Datei jede vorhandene Ressource genau einmal in ihrer neuesten Version, die gelöschte nicht und im Abschnitt `feedback` sein Feedback

#### Scenario: Keine fremden Daten

- **GIVEN** zwei Nutzer haben Daten, Einträge im Nutzergedächtnis und Feedback
- **WHEN** der erste Nutzer exportiert
- **THEN** enthält die Datei keine Ressource, keinen Gedächtnis-Eintrag und kein Feedback des zweiten Nutzers

#### Scenario: Nutzergedächtnis im Export

- **GIVEN** ein Nutzer hat zwei Einträge im Nutzergedächtnis, ein anderer Nutzer einen
- **WHEN** der erste Nutzer den Export anfordert
- **THEN** enthält der Abschnitt `userMemories` seine beiden Einträge mit Kategorie, Text, Zeitstempeln und Version, älteste zuerst, keinen fremden Eintrag, und die Schemaversion ist 2

#### Scenario: Feedback im Export

- **GIVEN** ein Nutzer hat ein Feedback gesendet, das ein Admin bereits angeschaut hat
- **WHEN** er den Export anfordert
- **THEN** enthält der Abschnitt `feedback` Art, Bereich, Quelle, Text, Status und Eingang, aber keine E-Mail und keine Admin-Daten
