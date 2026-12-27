## ADDED Requirements

### Requirement: Kein Clienttext aus dem MCP-Server im Log

Text, den ein Client an den MCP-Server sendet, etwa der Name eines unbekannten Werkzeugs, einer Ressource oder einer Methode, MUST NOT im Log stehen, auch nicht in einer Exception. Scheitert ein registriertes Werkzeug unerwartet, SHALL die API genau eine Fehlerzeile mit seinem Namen und der Exception schreiben. Den Text einer Ablehnung an den Assistenten MUST NOT sie loggen.

#### Scenario: Unbekannte Namen
- **GIVEN** eine verbundene App
- **WHEN** sie ein unbekanntes Werkzeug, eine unbekannte Ressource und eine unbekannte Methode aufruft
- **THEN** bekommt sie jeweils einen Fehler, und keine Logzeile enthält die gesendeten Namen

#### Scenario: Unerwarteter Fehler
- **GIVEN** die Abfrage hinter `get_water` wirft eine unerwartete Exception
- **WHEN** die verbundene App `get_water` aufruft
- **THEN** schreibt die API genau eine Fehlerzeile mit `get_water` und der Exception

#### Scenario: Ablehnung an den Assistenten
- **WHEN** `get_workout` ein Training nicht findet
- **THEN** bekommt die App den Fehlertext, und er steht nicht im Log
