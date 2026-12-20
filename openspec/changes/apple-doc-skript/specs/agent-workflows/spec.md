## MODIFIED Requirements

### Requirement: Apple-Entwicklerdoku-Quelle im Refinement
Belegt das Refinement Fremdverhalten mit Apple-Entwicklerdoku unter `developer.apple.com/documentation/<pfad>`, SHALL es die JSON-Quelle `https://developer.apple.com/tutorials/data/documentation/<pfad>.json` über `scripts/apple_doc.py <pfad>` als Text lesen, weil die gerenderte Seite beim Abruf oft nur den Titel liefert. Unterschemas SHALL es unter `<pfad>/<name>-data.dictionary.json` suchen. Liefert der Pfad kein JSON, SHALL das Skript mit Exit 2 die passenden Pfade der Elternseite nennen.

#### Scenario: Gerenderte Apple-Seite liefert nur den Titel
- **GIVEN** ein Akzeptanzkriterium hängt von einem Request-Body der App Store Connect API ab und der Abruf der gerenderten Doku-Seite liefert nur den Titel
- **WHEN** das Refinement den Beleg sucht
- **THEN** liest es mit `scripts/apple_doc.py` die JSON-Quelle unter `developer.apple.com/tutorials/data/documentation/<pfad>.json` und entnimmt Pflichtfelder und erlaubte Werte der Ausgabe aus `primaryContentSections[].items[]`

#### Scenario: Erlaubte Werte und Plattform eines Plist-Schlüssels
- **GIVEN** die JSON zu `bundleresources/information-property-list/wkbackgroundmodes`
- **WHEN** das Skript sie ausgibt
- **THEN** nennt die Ausgabe die Plattform watchOS mit Version 3.0 und den erlaubten Wert `workout-processing` mit seiner Beschreibung

#### Scenario: Pfad ohne Suffix liefert kein JSON
- **GIVEN** der Server antwortet für `watchconnectivity/wcsession/transferfile` mit 404 und HTML
- **WHEN** das Skript den Pfad liest
- **THEN** endet es mit Exit 2 und nennt aus `references[].url` der Elternseite `watchconnectivity/wcsession/transferfile(_:metadata:)`
