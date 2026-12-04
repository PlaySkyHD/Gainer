## MODIFIED Requirements

### Requirement: Datenschutzerklärung am Edge

Der Edge SHALL unter `/datenschutz` eine deutsche Datenschutzerklärung als `text/html; charset=utf-8` ohne Script liefern. Verantwortlicher, Kontakt-Mail, Hosting und Übermittlungen MUST er aus `GAINER_PRIVACY_CONTROLLER`, `GAINER_PRIVACY_CONTACT_EMAIL`, `GAINER_PRIVACY_HOSTING` und `GAINER_PRIVACY_TRANSFERS` einsetzen, ungesetzt als `[nicht konfiguriert]`; das Repository MUST keine dieser Angaben enthalten. Jede Aussage der Seite MUST dem Code entsprechen.

#### Scenario: Seite ohne Betreiberangaben
- **GIVEN** der Edge-Container läuft ohne die vier Variablen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** antwortet der Edge mit 200, `text/html; charset=utf-8` und der CSP `default-src 'none'; frame-ancestors 'none'`
- **AND** die Seite nennt OpenAI, enthält kein `<script` und zeigt `[nicht konfiguriert]` für Verantwortlichen, Kontakt, Hosting und Übermittlungen

#### Scenario: Seite mit Betreiberangaben
- **GIVEN** der Edge-Container läuft mit gesetzten Werten für die vier Variablen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite genau diese Werte statt `[nicht konfiguriert]`

## ADDED Requirements

### Requirement: Pflichtangaben der Datenschutzseite

Die Seite `/datenschutz` MUST die Abschnitte „Rechtsgrundlagen“, „Einwilligung und Widerruf“, „Wie lange Gainer Daten speichert“, „Empfänger und Drittländer“ und „Pflicht zur Angabe und automatisierte Entscheidungen“ enthalten. Sie MUST je Empfänger Zweck und Datenart nennen und die Aufbewahrung der Backups als Regel ohne Höchstfrist beschreiben. Für Gesundheitsdaten MUST sie die ausdrückliche Einwilligung als geplant nennen.

#### Scenario: Rechtsgrundlagen und Widerruf
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Seite Art. 6 Abs. 1 lit. b für Konto und Abgleich, lit. f mit dem Interesse „Schutz vor Missbrauch und Überlastung“ für die Begrenzung der Anfragen und lit. a für die KI-Funktionen
- **AND** sie enthält „Du kannst eine Einwilligung jederzeit für die Zukunft widerrufen.“ und den Weg Mehr → Datenschutz

#### Scenario: Speicherdauer ohne Höchstfrist
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Seite die Speicherung bis zur Löschung des Kontos, das Markieren gelöschter Trainings und die Backup-Regel mit 7 täglichen, 5 wöchentlichen und 12 monatlichen Ständen
- **AND** sie nennt keine feste Höchstfrist für Backups

#### Scenario: Pflicht zur Angabe und automatisierte Entscheidungen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** sagt die Seite, dass es ohne E-Mail-Adresse kein Konto gibt, die übrigen Angaben freiwillig sind und Gainer keine ausschließlich automatisierte Entscheidung mit rechtlicher oder ähnlich erheblicher Wirkung trifft

#### Scenario: Gespeicherte KI-Zustimmung genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Liste der gespeicherten Daten die KI-Zustimmung mit Fassung und Zeitpunkt

### Requirement: Keine überschießenden Aussagen auf der Datenschutzseite

Die Seite `/datenschutz` MUST NOT sagen, dass Apple-Health-Daten nicht an Dritte gehen oder dass Profil, Check-ins und Apple-Health-Daten bei OpenAI nicht mitgehen. Aussagen zu IP-Adressen und Zugriffsprotokollen MUST sie auf die Gainer-Dienste begrenzen. Sie MUST nennen, dass Suchbegriffe und Barcodes über den Gainer-Server an Open Food Facts gehen. Sie MUST NOT „kein Profiling“, eine feste Backup-Höchstfrist oder Art. 9 Abs. 2 lit. a als erfüllt enthalten.

#### Scenario: Alte Sätze ersetzt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite weder „nicht an Dritte weitergegeben“ noch „gehen nicht mit“ noch „Gainer speichert keine IP-Adressen“
- **AND** sie sagt, dass ein über MCP verbundener KI-Assistent auch aus Apple Health übernommene Werte abrufen kann

#### Scenario: Selbst eingegebene Inhalte bei OpenAI
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** sagt die Seite, dass Gainer Profil, Check-ins und Apple-Health-Daten nicht automatisch anhängt und Inhalte aus eigenem Text oder Foto mit der Eingabe übertragen werden

### Requirement: Datenschutz vor der Anmeldung

Der Anmelde- und Einladungsbildschirm SHALL unten den Verweis „Datenschutz“ zeigen. Ein Tipp MUST `MobileAppConfiguration.privacyPolicyUri` über `openExternalUrl` öffnen; ein Fehler erscheint als Hinweis ohne Absturz. Der Verweis MUST auch bei Textgröße 2 und eingeblendeter Tastatur erreichbar sein und darf keine Eingabefelder überdecken.

#### Scenario: Datenschutz vor der Anmeldung öffnen
- **GIVEN** die App ist mit dem API-Ursprung `https://api.gainer.example` konfiguriert und niemand ist angemeldet
- **WHEN** der Nutzer auf dem Anmeldebildschirm auf „Datenschutz“ tippt
- **THEN** öffnet die App `https://api.gainer.example/datenschutz`

#### Scenario: Auch beim Annehmen einer Einladung
- **GIVEN** der Bildschirm zeigt „Einladung annehmen“
- **WHEN** der Nutzer auf „Datenschutz“ tippt
- **THEN** öffnet die App die Datenschutzerklärung

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2
- **WHEN** der Anmeldebildschirm erscheint
- **THEN** ist „Datenschutz“ durch Scrollen erreichbar und überdeckt keine Eingabefelder
