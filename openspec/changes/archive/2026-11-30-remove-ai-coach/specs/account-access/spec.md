## MODIFIED Requirements

### Requirement: Serverseitig bestimmter Nutzerkontext

Das System SHALL die maßgebliche Nutzer-ID für jede fachliche Operation ausschließlich aus der authentifizierten Sitzung ableiten. Eine in Request, lokalem Datensatz oder KI-Werkzeugargument gelieferte Nutzer-ID MUST den Nutzerkontext niemals wechseln oder erweitern.

#### Scenario: Manipulierte Nutzer-ID in einer Mutation

- **GIVEN** Nutzer A ist authentifiziert und kennt die Nutzer-ID von Nutzer B
- **WHEN** Nutzer A eine Mutation mit der Nutzer-ID von Nutzer B übermittelt
- **THEN** wird die Anfrage abgelehnt, keine Entität verändert und kein Datensatz Nutzer B zugeordnet

#### Scenario: Nutzergebundenes KI-Werkzeug

- **GIVEN** Nutzer A ist authentifiziert und eine verbundene KI-App ruft ein MCP-Tool auf
- **WHEN** das Werkzeug Daten abfragt
- **THEN** begrenzt das Backend den Zugriff auf Nutzer A, ohne eine frei wählbare Nutzer-ID zu akzeptieren

## REMOVED Requirements

### Requirement: Export der eigenen Daten

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Export der eigenen Sync-Daten“ mit gleichem Inhalt ohne Coach.

## ADDED Requirements

### Requirement: Export der eigenen Sync-Daten

Das System SHALL einem angemeldeten Nutzer alle eigenen Daten als JSON-Datei bereitstellen, nur für den aus der Sitzung bestimmten Nutzer: den aktuellen Stand jeder Sync-Ressource ohne gelöschte. Der Export MUST NOT Passwörter, Passkeys, Sessions, Tokens, Geräte oder Integrationszugänge enthalten. Die Datei SHALL Format-Kennzeichen, Schemaversion, Exportzeitpunkt und Server-Revision tragen. Der Endpunkt MUST pro Nutzer begrenzt sein.

#### Scenario: Vollständiger Export

- **GIVEN** ein Nutzer hat Trainings, Ernährungstage und Check-ins, eine Ressource mehrfach geändert und eine gelöscht
- **WHEN** er den Export anfordert
- **THEN** enthält die Datei jede vorhandene Ressource genau einmal in ihrer neuesten Version und die gelöschte nicht

#### Scenario: Keine fremden Daten

- **GIVEN** zwei Nutzer haben Daten
- **WHEN** der erste Nutzer exportiert
- **THEN** enthält die Datei keine Ressource des zweiten Nutzers

