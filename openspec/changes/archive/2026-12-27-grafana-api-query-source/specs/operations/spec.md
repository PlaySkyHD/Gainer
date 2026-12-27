## ADDED Requirements

### Requirement: Dashboard-Abfragen an die Quelle gebunden

Jede Abfrage in `deploy/grafana/gainer-api.json` und `deploy/grafana/gainer-usage.json`, die eine bestimmte Zeile der API auswertet, MUST deren Stufe, Kategorie und Event-ID am Zeilenanfang verlangen.

#### Scenario: Gefälschte Zeile

- **GIVEN** eine Logzeile anderer Herkunft, deren Meldung den Text einer Request-Zeile, eines API-Starts oder einer Nutzungszeile samt Zeilenanfang nachahmt
- **WHEN** Grafana die Abfragen ausführt
- **THEN** ändert sie keines dieser Panels
