## ADDED Requirements

### Requirement: Gespeicherte Lebensmittel

Das System SHALL je Nutzer gespeicherte Lebensmittel führen: eigene (`Own`) und gemerkte aus BLS oder Open Food Facts. App und Server MUST Werte je 100 g und Portionen auf 0,01 runden und gleich prüfen: Name 1–200 und Marke bis 160 Zeichen, kcal je 100 g Pflicht bis 950, je Makro bis 100 g und zusammen bis 105 g, bis 10 Portionen und 5 Barcodes. Ein Barcode MUST unter aktiven Lebensmitteln eindeutig sein (`saved_food_barcode_taken`), höchstens 1.000 sind aktiv (`saved_food_limit_reached`).

#### Scenario: Pflichtfelder und fehlende Makros
- **GIVEN** ein neues Lebensmittel ohne Namen oder ohne kcal je 100 g
- **WHEN** App oder Server es prüfen
- **THEN** melden beide denselben Feldfehler, und ein Lebensmittel mit Name und kcal ohne Makros wird ohne Makros gespeichert, nicht mit 0

#### Scenario: Gerundete Werte
- **GIVEN** Open Food Facts liefert für „Skyr“ 3,575 g Eiweiß je 100 g, und der Nutzer merkt es sich
- **WHEN** er später nur die Kategorie ändert
- **THEN** stehen in App und Server 3,58 g Eiweiß, und die Quelle gilt nicht als von ihm geändert

#### Scenario: Barcode schon vergeben
- **GIVEN** Nutzer A hat „Skyr“ mit Barcode 4001234567890 aktiv und ein archiviertes „Quark“ mit demselben Barcode
- **WHEN** er „Skyr Natur“ mit diesem Barcode speichert oder „Quark“ wiederherstellt
- **THEN** lehnt das System beides mit `saved_food_barcode_taken` und dem Namen „Skyr“ ab
- **AND** nach dem Archivieren von „Skyr“ gelingt das Wiederherstellen von „Quark“

#### Scenario: Grenze von 1.000
- **GIVEN** Nutzer A hat 1.000 aktive und ein archiviertes gespeichertes Lebensmittel
- **WHEN** er ein weiteres anlegt oder das archivierte wiederherstellt
- **THEN** lehnt das System beides mit `saved_food_limit_reached` ab, und nach dem Archivieren eines anderen gelingt es

#### Scenario: Geänderte Katalogwerte
- **GIVEN** ein gemerktes BLS-Lebensmittel mit `valuesEditedByUser` false
- **WHEN** der Nutzer nur Kategorie oder Portionen ändert und danach die kcal
- **THEN** bleibt der Merker nach der ersten Speicherung false und ist nach der zweiten dauerhaft true

### Requirement: Standardmenge gespeicherter Lebensmittel

App und Server MUST die Standardmenge gleich bestimmen: Gramm und Stückzahl des zuletzt erfassten eigenen Eintrags in der Reihenfolge von „Zuletzt verwendet“, dessen Quell-Barcode einer der Barcodes ist, bei Lebensmitteln ohne Barcode mit gleichem Namen und gleicher Marke (getrimmt, ohne Groß-/Kleinschreibung). Ohne Treffer gilt die erste Portion mit Stückzahl 1, ohne Portion 100 g.

#### Scenario: Letzter Eintrag mit Barcode
- **GIVEN** „Skyr“ mit Barcode 4001234567890 wurde vorgestern mit 250 g und gestern mit 150 g erfasst
- **WHEN** App oder Server die Standardmenge bestimmen
- **THEN** ist sie 150 g

#### Scenario: Ohne passenden Eintrag
- **GIVEN** ein gespeichertes Lebensmittel ohne passenden Eintrag mit den Portionen „1 Becher“ 150 g und „1 Löffel“ 15 g
- **WHEN** die Standardmenge bestimmt wird
- **THEN** ist sie 150 g mit Stückzahl 1, und ohne Portionen 100 g

### Requirement: Snapshot aus gespeichertem Lebensmittel

Ein Eintrag oder Gericht-Bestandteil aus einem gespeicherten Lebensmittel MUST ein Snapshot ohne Referenz sein: Name, Marke und Werte je 100 g übernommen, Basis 100 g, Quelle „Eigenes Lebensmittel“ bei `Own`, sonst die gespeicherte Quelle und bei geänderten Werten mit „ (von dir geändert)“, Barcode gescannt, sonst der erste. Spätere Änderung oder Archivierung MUST vorhandene Snapshots unverändert lassen.

#### Scenario: Geändertes Open-Food-Facts-Lebensmittel erfassen
- **GIVEN** ein gemerktes Open-Food-Facts-Lebensmittel mit geänderten Werten und den Barcodes 4001234567890 und 4001234567891
- **WHEN** der Nutzer es ohne Scan erfasst
- **THEN** trägt der Eintrag die Quelle „Open Food Facts (von dir geändert)“, Barcode 4001234567890 und die Abrufzeit des Merkens

#### Scenario: Snapshot bleibt
- **GIVEN** ein Eintrag aus dem eigenen Lebensmittel „Protein-Shake“ mit 120 kcal je 100 g
- **WHEN** der Nutzer das Lebensmittel auf 130 kcal ändert und archiviert
- **THEN** zeigt der Eintrag weiter 120 kcal je 100 g

## MODIFIED Requirements

### Requirement: Manuelle und wiederverwendbare Lebensmittel

Die Anwendung MUST einen manuellen Eintrag mit frei benanntem Lebensmittel und validierten Nährwerten ermöglichen. Sie SHALL zuletzt beziehungsweise häufig verwendete eigene Snapshots und gespeicherte Lebensmittel lokal anbieten, ohne dafür eine externe Suche auszulösen oder Daten anderer Nutzer einzubeziehen.

#### Scenario: Produkt fehlt extern

- **GIVEN** Barcode-Lookup und Produktsuche liefern keinen geeigneten Treffer
- **WHEN** der Nutzer Name, Menge und Kilokalorien manuell eingibt
- **THEN** kann er den Eintrag ohne Open-Food-Facts-Abhängigkeit speichern und später wiederverwenden

#### Scenario: Zuletzt verwendetes Lebensmittel offline wählen

- **GIVEN** ein eigener früherer Snapshot ist lokal vorhanden und das Gerät ist offline
- **WHEN** der Nutzer ihn erneut auswählt und die Menge ändert
- **THEN** wird ein neuer lokaler Ernährungseintrag mit eigenem Snapshot und Outbox-Mutation angelegt

#### Scenario: Gespeichertes Lebensmittel offline per Barcode finden

- **GIVEN** Nutzer A hat „Skyr“ mit Barcode 4001234567890 gespeichert, und das Gerät ist offline
- **WHEN** die App-Datenschicht diesen Barcode nachschlägt
- **THEN** liefert sie „Skyr“ aus dem lokalen Bestand ohne externen Aufruf, ein archiviertes Lebensmittel nicht
