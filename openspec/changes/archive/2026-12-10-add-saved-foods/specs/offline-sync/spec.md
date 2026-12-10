## ADDED Requirements

### Requirement: Gespeicherte Lebensmittel in Protokoll 13

`SavedFood` MUST Protokoll 13 verlangen und mit `saveSavedFood` (Anlegen, Ersetzen, Wiederherstellen) und `archiveSavedFood` idempotent je Mutation synchronisieren. Pull, Registrierung und Push einer älteren App für ein Konto mit gespeicherten Lebensmitteln MUST mit `upgrade_required` enden. Vergebener Barcode und erreichte Grenze MUST als Konflikt mit eigenem Code ankommen, den die App mit lokalem Stand festhält.

#### Scenario: App mit Protokoll 12 nach gespeichertem Lebensmittel
- **GIVEN** ein Gerät des Kontos mit Protokoll 13 hat „Skyr“ gespeichert
- **WHEN** eine App mit Protokoll 12 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 13 erhält „Skyr“

#### Scenario: Offline angelegt, geändert, archiviert und wiederhergestellt
- **GIVEN** die App legt offline „Skyr“ an, ändert die kcal, archiviert und stellt es wieder her
- **WHEN** das Gerät wieder online ist und die Mutation wiederholt gesendet wird
- **THEN** hat der Server „Skyr“ aktiv mit den geänderten kcal, das wiederholte Senden erzeugt keine weitere Version, und eine Neuinstallation zieht es vollständig

#### Scenario: Barcode-Konflikt bleibt sichtbar
- **GIVEN** das Telefon hat offline „Skyr Natur“ mit einem Barcode angelegt, den inzwischen der Assistent für „Skyr“ vergeben hat
- **WHEN** das Telefon synchronisiert
- **THEN** antwortet der Server mit 409 `saved_food_barcode_taken`, „Skyr Natur“ bleibt lokal erhalten und steht mit „Lokalen Stand erzwingen“ in der Konfliktliste

### Requirement: Gespeicherte Lebensmittel zusammenführen

Für gespeicherte Lebensmittel MUST die App fremde Änderungen je Feld zusammenführen, die Werte je 100 g je Nährwert; Portionen und Barcodes gelten je als ein Wert. Archiviert nur die fremde Seite, während eigene Änderungen warten, MUST es ein Konflikt sein. Ein Archivieren MUST nie mit einem wartenden Anlegen oder wartenden Änderungen verschmelzen; abweichend von „Ein wartender Stand je Ressource“, „Fremde Änderungen zusammenführen“ und „Lokalen Stand erzwingen“ warten dann zwei Einträge.

#### Scenario: Verschiedene Felder
- **GIVEN** das Telefon hat offline den Namen von „Skyr“ geändert, und der Assistent hat die Portionen ersetzt
- **WHEN** das Telefon synchronisiert
- **THEN** stehen beide Änderungen im Lebensmittel, ohne Konflikt

#### Scenario: Archivieren nach wartender Änderung
- **GIVEN** das Telefon hat offline die kcal von „Skyr“ geändert
- **WHEN** der Nutzer „Skyr“ danach archiviert
- **THEN** warten die Änderung und das Archivieren als zwei Einträge, und der Server erhält beide

#### Scenario: Lokalen Stand erzwingen nach Archivieren
- **GIVEN** die kcal-Änderung und das Archivieren von „Skyr“ warten, und die Änderung steht in der Konfliktliste
- **WHEN** der Nutzer „Lokalen Stand erzwingen“ wählt
- **THEN** erhält der Server erst die geänderten kcal und danach das Archivieren

#### Scenario: Fremde Änderung nach Ändern und Archivieren
- **GIVEN** das Telefon hat offline eine Portion von „Skyr“ geändert und „Skyr“ danach archiviert, und der Assistent hat es umbenannt
- **WHEN** das Telefon synchronisiert
- **THEN** erhält der Server erst die Portion mit dem neuen Namen und danach das Archivieren

#### Scenario: Beide Seiten archivieren
- **GIVEN** das Telefon hat offline eine Portion von „Skyr“ geändert und „Skyr“ danach archiviert, und der Assistent hat es ebenfalls archiviert
- **WHEN** das Telefon synchronisiert
- **THEN** entsteht kein Konflikt, und der Server hat „Skyr“ archiviert mit der geänderten Portion

#### Scenario: Barcodes von beiden Seiten geändert
- **GIVEN** das Telefon hat einen Barcode ergänzt, und der Assistent hat einen anderen ergänzt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das Lebensmittel in der Konfliktliste mit lokalem und Serverstand

## MODIFIED Requirements

### Requirement: Ernährungs-Payload-Parität prüfen

Ein automatisierter Test MUST jeden serialisierten Schlüssel von Ernährungseinträgen (Tag und Tagesvorlage), Gerichtsbestandteilen und gespeicherten Lebensmitteln, einschließlich der verschachtelten Nährwerte pro 100 g, über den öffentlichen Sync-Codec gegen den Server-Payload abgleichen. Abweichungen MUST ausschließlich in einer expliziten Zuordnung begründet sein; ein unbekannter Schlüssel ohne Zuordnung MUST den Test mit Feldpfad scheitern lassen.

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

#### Scenario: Gespeichertes Lebensmittel
- **GIVEN** ein gespeichertes Lebensmittel mit Portionen, Barcodes und Werten je 100 g ohne Salz
- **WHEN** der Codec `saveSavedFood` erzeugt
- **THEN** enthält der Payload jeden Schlüssel des Modells außer Status und Zeitstempeln, `per100Grams` als Objekt mit `saltGrams` null, und ein neuer Schlüssel ohne Zuordnung lässt den Test scheitern
