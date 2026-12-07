## ADDED Requirements

### Requirement: Ernährungs-Payload-Parität prüfen

Ein automatisierter Test MUST jeden serialisierten Schlüssel von Ernährungseinträgen (Tag und Tagesvorlage) und Gerichtsbestandteilen, einschließlich der verschachtelten Nährwerte pro 100 g, über den öffentlichen Sync-Codec gegen den Server-Payload abgleichen. Abweichungen MUST ausschließlich in einer expliziten Zuordnung begründet sein; ein unbekannter Schlüssel ohne Zuordnung MUST den Test mit Feldpfad scheitern lassen.

#### Scenario: Neues serialisiertes Feld ohne Zuordnung
- **GIVEN** ein Eintrag serialisiert einen zusätzlichen Schlüssel, den die Zuordnung nicht kennt
- **WHEN** der Paritätstest läuft
- **THEN** scheitert er und nennt den Feldpfad des Schlüssels

#### Scenario: Verschachtelter Nährwert
- **GIVEN** ein Eintrag mit 150 g und Ballaststoffen 3 g pro 100 g
- **WHEN** der Codec den Tages-Payload erzeugt
- **THEN** enthält der Eintrag `fiberGramsPer100Grams` 3 und ein neuer Schlüssel unter `per100Grams` ohne Zuordnung lässt den Test scheitern

#### Scenario: Absichtliche Auslassung
- **GIVEN** ein Eintrag serialisiert berechnete `totals`
- **WHEN** der Codec den Payload erzeugt
- **THEN** fehlen `totals` im Payload, und die Begründung steht einmal in der Zuordnung

#### Scenario: Optionale Abwesenheit
- **GIVEN** ein Eintrag ohne Salz, Ballaststoffe, Koffein, Stückwerte und Uhrzeit, aber mit Ballaststoffen 0 in einem zweiten Eintrag
- **WHEN** der Codec den Payload erzeugt
- **THEN** fehlen die ungesetzten Schlüssel im ersten Eintrag und der zweite sendet `fiberGramsPer100Grams` 0
