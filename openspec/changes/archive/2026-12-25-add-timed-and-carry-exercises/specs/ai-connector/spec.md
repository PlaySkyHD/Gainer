## ADDED Requirements

### Requirement: Zeit- und Streckensätze über MCP

Lesetools SHALL Dauer und Strecke der Sätze, die neuen Rekordarten und den Vergleich bei Zeit und Strecke liefern. `log_workout` und `update_workout` MUST Dauer und Strecke schreiben und Werte ablehnen, die nicht zum Übungstyp passen, auch ein Gewicht bei „auf Zeit“; die Meldung nennt die erwarteten Felder. `save_exercise` SHALL die neuen Übungstypen annehmen. Diese Schreibtools verlangen eine App ab `SyncProtocol.TimedSetsVersion`.

#### Scenario: Unterarmstütz nachtragen
- **GIVEN** Nutzer A mit einer aktuellen App
- **WHEN** der Assistent ein Training mit Unterarmstütz und 60 Sekunden einträgt
- **THEN** liefert `get_workout` für A 60 Sekunden ohne Wiederholungen, und Nutzer B sieht das Training nicht

#### Scenario: Wiederholungen für eine Halteübung
- **GIVEN** ein Unterarmstütz auf Zeit
- **WHEN** der Assistent 12 Wiederholungen eintragen will
- **THEN** lehnt das Tool ab und nennt die Dauer in Sekunden als erwartetes Feld
