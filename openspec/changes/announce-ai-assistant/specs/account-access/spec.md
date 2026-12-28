# Delta: account-access

## MODIFIED Requirements

### Requirement: Verbundene Apps in der App

Die App SHALL unter „Mehr“ in der Gruppe „KI-Assistent“ direkt unter „Über dich“ den Screen „KI-Assistent“ anbieten: je App Name, Verbindungsdatum, letzte Nutzung und bei Schreibrecht der Hinweis „darf eintragen“, Trennen nach Bestätigung und danach eine neu geladene Liste. Auch mit verbundenen Apps SHALL er die kopierbare MCP-Adresse und eine Anleitung mit Schritten für ChatGPT und Claude anbieten. Während eine Trennung läuft, MUST NOT eine weitere angeboten werden.

#### Scenario: ChatGPT trennen
- **GIVEN** ChatGPT ist als App verbunden
- **WHEN** der Nutzer die Zeile antippt und „Trennen“ wählt
- **THEN** ruft die App `DELETE /api/v1/auth/connectors/{id}` auf und lädt die Liste neu, ChatGPT steht nicht mehr darin

#### Scenario: Keine App verbunden
- **GIVEN** das Konto hat keine verbundene App
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** sieht er „Kein Assistent verbunden“, einen Satz zur Einrichtung und die MCP-Adresse, die er per Tippen kopiert

#### Scenario: Weiteren Assistenten hinzufügen
- **GIVEN** ChatGPT ist bereits verbunden
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** sieht er unter „Assistent hinzufügen“ weiterhin die MCP-Adresse und „KI-Assistent verbinden“

#### Scenario: Anleitung öffnen
- **GIVEN** der Nutzer ist in „KI-Assistent“
- **WHEN** er „KI-Assistent verbinden“ antippt
- **THEN** sieht er die MCP-Adresse, die er per Tippen kopiert, nummerierte Schritte für ChatGPT und für Claude und die Hinweise, dass der Assistent lesen darf, Eintragen nur nach eigener Freigabe auf der Passkey-Seite möglich ist, ein Passkey nötig ist und sich die Verbindung jederzeit trennen lässt
- **AND** ohne Passkey steht „Passkey anlegen“ ganz oben und verschwindet nach dem Anlegen; bei Ladefehler oder ohne Verbindung fehlt die Zeile
- **AND** er kann einen Text kopieren, mit dem der Assistent Pläne und Trainings aus Screenshots einträgt

#### Scenario: Offline
- **GIVEN** das Gerät hat keine Verbindung zum Server
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** sieht er den Hinweis, dass verbundene Apps nur mit Verbindung verwaltet werden, und „Erneut versuchen“, aber weder MCP-Adresse noch Anleitung, weil sich ohne Verbindung kein Assistent freigeben lässt

#### Scenario: Assistent darf eintragen
- **GIVEN** Claude ist mit Schreibrecht verbunden
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** zeigt Claudes Zeile „darf eintragen“

## ADDED Requirements

### Requirement: Einmaliger Hinweis auf den KI-Assistenten

Ohne verbundenen Assistenten SHALL die App nach dem Start einmal je Konto und Gerät ein Sheet zeigen: für neue Konten die Auswahl „Bisherige Trainings mitbringen“, sonst den Hinweis „Gainer mit deinem KI-Assistenten nutzen“. Schließt der Nutzer es, gilt es als gesehen. Offline, bei Ladefehler, während einer laufenden Einheit, bei offener Einladung oder in einem Start mit „Neu in Gainer“ MUST es ausbleiben und nicht als gesehen gelten.

#### Scenario: Bestehendes Konto
- **GIVEN** ein bestehendes Konto ist online und hat keinen Assistenten verbunden
- **WHEN** die App startet
- **THEN** erscheint der Hinweis mit „Einrichten“ und „Später“
- **AND** nach „Später“, Wischen, X oder Tippen auf den Hintergrund erscheint er auch nach einem Neustart nicht wieder

#### Scenario: Neues Konto
- **GIVEN** ein Konto ohne Plan, beendetes Training, Check-in und Ernährungsziel
- **WHEN** der erste vollständige Sync endet
- **THEN** erscheint statt des Hinweises einmal die Auswahl mit „KI-Assistent verbinden“ unter „Empfohlen“

#### Scenario: Assistent schon verbunden
- **GIVEN** ChatGPT ist verbunden
- **WHEN** die App startet
- **THEN** erscheint keins von beiden, auch nicht nach späterem Trennen

#### Scenario: Unpassender Start
- **GIVEN** das Gerät ist offline, die Verbindungen lassen sich nicht laden, ein Training oder eine Cardio-Einheit läuft oder „Neu in Gainer“ ist in diesem Start erschienen
- **WHEN** die App startet
- **THEN** erscheint nichts
- **AND** das Sheet erscheint beim nächsten passenden Start

#### Scenario: Einladung kommt dazwischen
- **GIVEN** das Sheet ist offen
- **WHEN** ein Einladungslink eintrifft
- **THEN** weicht das Sheet dem Einladungsdialog
- **AND** es erscheint wieder, wenn der Nutzer die Einladung abbricht

#### Scenario: Zweites Konto auf demselben Gerät
- **GIVEN** das erste Konto hat den Hinweis geschlossen
- **WHEN** sich ein zweites Konto ohne Assistenten anmeldet
- **THEN** sieht es sein eigenes Sheet

### Requirement: Trainings mitbringen unter Mehr

„Mehr“ SHALL in der Gruppe „KI-Assistent“ den Verbindungsstand „Verbunden“ oder „Nicht verbunden“ zeigen, ohne bekannten Stand keinen Wert, und die Auswahl „Bisherige Trainings mitbringen“ jederzeit anbieten, auch bestehenden Konten. Die Auswahl MUST den KI-Assistenten als Empfehlung nennen und zur Anleitung führen.

#### Scenario: Stand der Verbindung
- **GIVEN** kein Assistent ist verbunden und „Mehr“ zeigt „Nicht verbunden“
- **WHEN** der Nutzer einen Assistenten verbindet und zu „Mehr“ zurückkehrt
- **THEN** steht dort „Verbunden“

#### Scenario: Auswahl erneut öffnen
- **GIVEN** der Nutzer hat das Sheet nach dem Start schon geschlossen
- **WHEN** er „Trainings mitbringen“ antippt
- **THEN** sieht er die Auswahl mit „KI-Assistent verbinden“ unter „Empfohlen“ und „Schließen“

#### Scenario: Text für den Assistenten kopieren
- **GIVEN** der Nutzer hat aus der Auswahl die Anleitung geöffnet
- **WHEN** er „Text für den Assistenten kopieren“ antippt
- **THEN** liegt der Text in der Zwischenablage und die Zeile meldet „Kopiert“
- **AND** scheitert das Kopieren, meldet sie „Kopieren fehlgeschlagen“
