## ADDED Requirements

### Requirement: Körpermaße lesen über MCP

`list_body_measurements` SHALL die Messungen des verbundenen Nutzers in einem Zeitraum von höchstens 3660 Tagen (Standard 366) liefern, älteste zuerst, und je Maß im Zeitraum ersten, vorherigen und letzten Wert mit Datum sowie beide Veränderungen, gerechnet wie in der App. Ein nicht gemessenes Maß MUST leer sein; Tage ohne Werte MUST fehlen.

#### Scenario: Maße lesen
- **GIVEN** zwei Nutzer mit Messungen, der verbundene mit Taille 84 und 82,5 cm
- **WHEN** der Assistent `list_body_measurements` aufruft
- **THEN** erhält er nur dessen Tage und für die Taille 82,5 cm mit −1,5 cm zur vorherigen Messung

### Requirement: Körpermaße schreiben über MCP

`save_body_measurements` SHALL Maße eines Tages bis heute setzen und mit `clear` leeren; andere Maße des Tages MUST bleiben. Ändern oder Leeren gespeicherter Werte MUST vorher bestätigt werden, neue Werte in leeren Maßen nicht. Ein Maß zugleich als Wert und in `clear` MUST ein Fehler sein. Das Schreibgerät MUST mindestens `SyncProtocol.BodyMeasurementsVersion` sprechen.

#### Scenario: Neue Werte und Korrektur
- **GIVEN** heute ist die Taille mit 82,5 cm gespeichert
- **WHEN** der Assistent die Hüfte mit 98 cm einträgt und danach die Taille auf 82 cm ändert
- **THEN** wird die Hüfte sofort gespeichert, die Taille erst nach der Bestätigung

#### Scenario: Messung löschen
- **GIVEN** ein Tag mit Taille und Hüfte
- **WHEN** der Assistent beide mit `clear` leert und der Nutzer bestätigt
- **THEN** listet `list_body_measurements` den Tag nicht mehr

#### Scenario: Schreibgerät zu alt
- **GIVEN** das aktive Schreibgerät spricht ein Protokoll unter `SyncProtocol.BodyMeasurementsVersion`
- **WHEN** der Assistent Maße einträgt
- **THEN** lehnt das Tool ab und nennt das nötige App-Update
