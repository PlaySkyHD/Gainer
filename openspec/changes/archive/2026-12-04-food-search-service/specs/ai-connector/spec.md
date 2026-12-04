# Spec Delta

## ADDED Requirements

### Requirement: Suchfehler mit Ursache

Scheitert `search_foods`, MUST die Fehlermeldung die Ursache nennen: eigenes Suchbudget erschöpft, Suche des Anbieters vorübergehend nicht verfügbar, Zeitüberschreitung, unbrauchbare Antwort oder nicht verarbeitbarer Suchtext. Sie MUST NOT Statuscodes oder Antwortinhalte des Anbieters enthalten. Die Meldungen von `get_food_by_barcode` bleiben davon unberührt.

#### Scenario: Suche des Anbieters gedrosselt

- **GIVEN** Open Food Facts beantwortet die Suche mit `503`
- **WHEN** die verbundene App `search_foods` mit „Erbsen Karotten“ aufruft
- **THEN** nennt der Fehler die Suche als vorübergehend nicht verfügbar und verweist auf `get_food_by_barcode`, ohne `503` oder Antwortinhalt
- **AND** ist nur das eigene Suchbudget erschöpft, nennt der Fehler stattdessen zu viele Suchen in der letzten Minute
