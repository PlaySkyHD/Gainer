# meal-tracking

## ADDED Requirements

### Requirement: Uhrzeit je Eintrag

Jeder Ernährungseintrag SHALL eine lokale Uhrzeit mit Minutengenauigkeit tragen. Ein neuer Eintrag für heute MUST ohne Änderung die aktuelle Uhrzeit erhalten, für andere Tage die Standardzeit seiner Mahlzeit (Frühstück 08:00, Mittagessen 12:00, Abendessen 19:00, Snacks 15:00). Der Nutzer SHALL die Uhrzeit beim Erfassen und im Bearbeiten-Sheet ändern können. Mahlzeit und Position MUST weiterhin Gruppierung und Reihenfolge bestimmen.

#### Scenario: Eintrag für heute
- **GIVEN** es ist 14:37 und der Nutzer erfasst Skyr im Frühstück für heute
- **WHEN** er die Uhrzeit nicht ändert
- **THEN** trägt der Eintrag 14:37 und steht weiter im Frühstück

#### Scenario: Eintrag für gestern
- **GIVEN** der Nutzer erfasst für gestern Reis im Abendessen
- **WHEN** er die Uhrzeit nicht ändert
- **THEN** trägt der Eintrag 19:00

#### Scenario: Uhrzeit ändern
- **GIVEN** ein Eintrag mit 08:00
- **WHEN** der Nutzer im Bearbeiten-Sheet 09:15 wählt
- **THEN** zeigt die Eintragszeile 09:15 und der Eintrag wird mit 09:15 synchronisiert

#### Scenario: Bestehende Einträge nach dem Update
- **GIVEN** vor dem Update je ein Eintrag in allen vier Mahlzeiten
- **WHEN** die Migration läuft
- **THEN** tragen sie 08:00, 12:00, 19:00 und 15:00

### Requirement: Uhrzeit bedienbar und lesbar

Die Zeitwahl MUST mit VoiceOver bedienbar sein und ihren Wert ansagen. Die Eintragszeile MUST die Uhrzeit auch bei großer Schrift ohne Überlauf zeigen.

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2
- **WHEN** der Nutzer einen Tag mit Einträgen öffnet
- **THEN** ist die Uhrzeit jeder Zeile lesbar und nichts läuft über

## MODIFIED Requirements

### Requirement: Kompatibilität mit älteren Apps

Der Server SHALL Sync-Payloads ohne Ballaststofffelder annehmen und die Werte leer lassen. Die App SHALL Ballaststoffe nur senden, wenn ein Wert gesetzt ist. Fehlt einem Eintrag die Uhrzeit, MUST der Server die gespeicherte Uhrzeit derselben Eintrags-ID am Tag behalten, sonst die Standardzeit der Mahlzeit setzen, ohne Konflikt.

#### Scenario: Alte App sendet Eintrag
- **GIVEN** eine App-Version ohne Ballaststoffe
- **WHEN** sie einen Tag mit einem Eintrag synchronisiert
- **THEN** speichert der Server den Eintrag mit leeren Ballaststoffen und meldet keinen Konflikt

#### Scenario: Alte App ohne Uhrzeit
- **GIVEN** ein Tag mit einem Kaffee um 07:30 und eine App ohne Uhrzeitfeld
- **WHEN** sie den Tag mit dem Kaffee und einem neuen Snack speichert
- **THEN** behält der Kaffee 07:30, der Snack erhält 15:00 und es gibt keinen Konflikt
