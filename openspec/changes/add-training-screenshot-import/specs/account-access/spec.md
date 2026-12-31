# account-access Spec Delta

## MODIFIED Requirements

### Requirement: Trainings mitbringen unter Mehr

„Mehr“ SHALL in der Gruppe „KI-Assistent“ den Verbindungsstand „Verbunden“ oder „Nicht verbunden“ zeigen, ohne bekannten Stand keinen Wert, und die Auswahl „Bisherige Trainings mitbringen“ jederzeit anbieten, auch bestehenden Konten. Die Auswahl MUST „Aus Screenshots übernehmen“ als Empfehlung nennen und den KI-Assistenten als weitere Möglichkeit, der zur Anleitung führt.

#### Scenario: Stand der Verbindung
- **GIVEN** kein Assistent ist verbunden und „Mehr“ zeigt „Nicht verbunden“
- **WHEN** der Nutzer einen Assistenten verbindet und zu „Mehr“ zurückkehrt
- **THEN** steht dort „Verbunden“

#### Scenario: Auswahl erneut öffnen
- **GIVEN** der Nutzer hat das Sheet nach dem Start schon geschlossen
- **WHEN** er „Trainings mitbringen“ antippt
- **THEN** sieht er die Auswahl mit „Aus Screenshots übernehmen“ unter „Empfohlen“, „KI-Assistent verbinden“ unter „Weitere Möglichkeit“ und „Schließen“

#### Scenario: Text für den Assistenten kopieren
- **GIVEN** der Nutzer hat aus der Auswahl die Anleitung geöffnet
- **WHEN** er „Text für den Assistenten kopieren“ antippt
- **THEN** liegt der Text in der Zwischenablage und die Zeile meldet „Kopiert“
- **AND** scheitert das Kopieren, meldet sie „Kopieren fehlgeschlagen“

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
- **THEN** erscheint statt des Hinweises einmal die Auswahl mit „Aus Screenshots übernehmen“ unter „Empfohlen“ und „KI-Assistent verbinden“ unter „Weitere Möglichkeit“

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
