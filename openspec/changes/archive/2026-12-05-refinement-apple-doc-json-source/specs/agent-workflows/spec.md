## ADDED Requirements

### Requirement: Apple-Entwicklerdoku-Quelle im Refinement
Belegt das Refinement Fremdverhalten mit Apple-Entwicklerdoku unter `developer.apple.com/documentation/<pfad>`, SHALL es die JSON-Quelle `https://developer.apple.com/tutorials/data/documentation/<pfad>.json` lesen, weil die gerenderte Seite beim Abruf oft nur den Titel liefert. Unterschemas SHALL es unter `<pfad>/<name>-data.dictionary.json` suchen.

#### Scenario: Gerenderte Apple-Seite liefert nur den Titel
- **GIVEN** ein Akzeptanzkriterium hängt von einem Request-Body der App Store Connect API ab und der Abruf der gerenderten Doku-Seite liefert nur den Titel
- **WHEN** das Refinement den Beleg sucht
- **THEN** liest es per `curl` die JSON-Quelle unter `developer.apple.com/tutorials/data/documentation/<pfad>.json` und entnimmt Pflichtfelder und erlaubte Werte aus `primaryContentSections[].items[]`
