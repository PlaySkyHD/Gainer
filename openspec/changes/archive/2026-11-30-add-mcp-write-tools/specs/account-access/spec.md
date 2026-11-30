## MODIFIED Requirements

### Requirement: Verbundene Apps verwalten

`GET /api/v1/auth/connectors` SHALL die aktiven verbundenen Apps des Kontos mit Name, Erstellung, letzter Nutzung und Schreibrecht (`canWrite`) liefern, `DELETE /api/v1/auth/connectors/{id}` SHALL eine davon sofort widerrufen. Beide MUST nur mit einem App-Token funktionieren und MUST NOT Sessions anderer Konten oder Geräte-Sessions betreffen.

#### Scenario: Widerruf
- **GIVEN** ChatGPT ist als App verbunden
- **WHEN** der Nutzer sie in Gainer widerruft
- **THEN** antwortet der MCP-Endpunkt auf das bisherige Token mit 401

#### Scenario: Schreibrecht sichtbar
- **GIVEN** Claude ist mit Schreibrecht verbunden, ChatGPT nur lesend
- **WHEN** die App `GET /api/v1/auth/connectors` aufruft
- **THEN** trägt Claude `canWrite: true` und ChatGPT `canWrite: false`

### Requirement: Verbundene Apps in der App

Die App SHALL im Profil neben den Passkeys den Screen „Verbundene Apps“ anbieten: je App Name, Verbindungsdatum, letzte Nutzung und bei Schreibrecht der Hinweis „darf eintragen“, Trennen nach Bestätigung und danach eine neu geladene Liste. Auch mit verbundenen Apps SHALL er die kopierbare MCP-Adresse und eine Anleitung mit Schritten für ChatGPT und Claude anbieten. Während eine Trennung läuft, MUST NOT eine weitere angeboten werden.

#### Scenario: ChatGPT trennen
- **GIVEN** ChatGPT ist als App verbunden
- **WHEN** der Nutzer die Zeile antippt und „Trennen“ wählt
- **THEN** ruft die App `DELETE /api/v1/auth/connectors/{id}` auf und lädt die Liste neu, ChatGPT steht nicht mehr darin

#### Scenario: Keine App verbunden
- **GIVEN** das Konto hat keine verbundene App
- **WHEN** der Nutzer „Verbundene Apps“ öffnet
- **THEN** sieht er „Kein Assistent verbunden“, einen Satz zur Einrichtung und die MCP-Adresse, die er per Tippen kopiert

#### Scenario: Weiteren Assistenten hinzufügen
- **GIVEN** ChatGPT ist bereits verbunden
- **WHEN** der Nutzer „Verbundene Apps“ öffnet
- **THEN** sieht er unter „Assistent hinzufügen“ weiterhin die MCP-Adresse und „KI-Assistent verbinden“

#### Scenario: Anleitung öffnen
- **GIVEN** der Nutzer ist in „Verbundene Apps“
- **WHEN** er „KI-Assistent verbinden“ antippt
- **THEN** sieht er die MCP-Adresse, die er per Tippen kopiert, nummerierte Schritte für ChatGPT und für Claude und die Hinweise, dass der Assistent lesen darf, Eintragen nur nach eigener Freigabe auf der Passkey-Seite möglich ist, ein Passkey nötig ist und sich die Verbindung jederzeit trennen lässt

#### Scenario: Offline
- **GIVEN** das Gerät hat keine Verbindung zum Server
- **WHEN** der Nutzer „Verbundene Apps“ öffnet
- **THEN** sieht er den Hinweis, dass verbundene Apps nur mit Verbindung verwaltet werden, und „Erneut versuchen“, aber weder MCP-Adresse noch Anleitung, weil sich ohne Verbindung kein Assistent freigeben lässt

#### Scenario: Assistent darf eintragen
- **GIVEN** Claude ist mit Schreibrecht verbunden
- **WHEN** der Nutzer „Verbundene Apps“ öffnet
- **THEN** zeigt Claudes Zeile „darf eintragen“
