## ADDED Requirements

### Requirement: Datenschutzseite nennt die Kontolöschung

Der Abschnitt „Wie lange Gainer Daten speichert“ auf `/datenschutz` MUST nennen, dass der Betreiber ein Konto auf Anfrage per E-Mail löscht, Backups die Daten noch bis zu 12 Monate enthalten, die Löschung nach einer Wiederherstellung erneut ausgeführt wird und die Konto-GUID bis zu 90 Tage bleibt, damit Geräte ihre Kopie löschen.

#### Scenario: Löschung beschrieben
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Sicherungen enthalten deine Daten danach noch bis zu 12 Monate.“ und „Nach einer Wiederherstellung aus einer Sicherung führt der Betreiber die Löschung erneut aus.“
- **AND** sie nennt die Konto-GUID mit „bis zu 90 Tage“ und sagt nicht mehr „in der App ist das noch nicht möglich“

## MODIFIED Requirements

### Requirement: Pflichtangaben der Datenschutzseite

Die Seite `/datenschutz` MUST die Abschnitte „Rechtsgrundlagen“, „Einwilligung und Widerruf“, „Wie lange Gainer Daten speichert“, „Empfänger und Drittländer“ und „Pflicht zur Angabe und automatisierte Entscheidungen“ enthalten. Sie MUST je Empfänger Zweck und Datenart nennen und die Aufbewahrung der Backups als Regel mit der Folge „bis zu 12 Monate“ beschreiben. Für Gesundheitsdaten MUST sie die ausdrückliche Einwilligung als geplant nennen.

#### Scenario: Rechtsgrundlagen und Widerruf
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Seite Art. 6 Abs. 1 lit. b für Konto und Abgleich, lit. f mit dem Interesse „Schutz vor Missbrauch und Überlastung“ für die Begrenzung der Anfragen und lit. a für die KI-Funktionen
- **AND** sie enthält „Du kannst eine Einwilligung jederzeit für die Zukunft widerrufen.“ und den Weg Mehr → Datenschutz

#### Scenario: Speicherdauer ohne Höchstfrist
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Seite die Speicherung bis zur Löschung des Kontos, das Markieren gelöschter Trainings und die Backup-Regel mit 7 täglichen, 5 wöchentlichen und 12 monatlichen Ständen
- **AND** sie sagt, dass Backups gelöschte Daten noch bis zu 12 Monate enthalten

#### Scenario: Pflicht zur Angabe und automatisierte Entscheidungen
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** sagt die Seite, dass es ohne E-Mail-Adresse kein Konto gibt, die übrigen Angaben freiwillig sind und Gainer keine ausschließlich automatisierte Entscheidung mit rechtlicher oder ähnlich erheblicher Wirkung trifft

#### Scenario: Gespeicherte KI-Zustimmung genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt die Liste der gespeicherten Daten die KI-Zustimmung mit Fassung und Zeitpunkt

### Requirement: Keine überschießenden Aussagen auf der Datenschutzseite

Die Seite `/datenschutz` MUST NOT sagen, dass Apple-Health-Daten nicht an Dritte gehen oder dass Profil, Check-ins und Apple-Health-Daten bei OpenAI nicht mitgehen. Aussagen zu IP-Adressen und Zugriffsprotokollen MUST sie auf die Gainer-Dienste begrenzen. Sie MUST nennen, dass Suchbegriffe und Barcodes über den Gainer-Server an Open Food Facts gehen. Sie MUST NOT „kein Profiling“ oder Art. 9 Abs. 2 lit. a als erfüllt enthalten.

#### Scenario: Alte Sätze ersetzt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite weder „nicht an Dritte weitergegeben“ noch „gehen nicht mit“ noch „Gainer speichert keine IP-Adressen“
- **AND** sie sagt, dass ein über MCP verbundener KI-Assistent auch aus Apple Health übernommene Werte abrufen kann

#### Scenario: Selbst eingegebene Inhalte bei OpenAI
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** sagt die Seite, dass Gainer Profil, Check-ins und Apple-Health-Daten nicht automatisch anhängt und Inhalte aus eigenem Text oder Foto mit der Eingabe übertragen werden
