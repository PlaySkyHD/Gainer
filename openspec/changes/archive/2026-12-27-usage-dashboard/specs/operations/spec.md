## ADDED Requirements

### Requirement: Nutzungssummen im Betriebsprotokoll

Die API SHALL alle 15 Minuten eine Logzeile mit der Anzahl freigeschalteter Konten, neuer Konten in 30 Tagen und aktiver Konten in 24 Stunden, 7 und 30 Tagen schreiben, dazu App und KI-Assistent getrennt, sowie je genutztem MCP-Tool, Sync-Operation und Strava-Export eine Zeile mit Ergebnis und Anzahl. Die Zeilen MUST NOT Konto-ID, E-Mail, Gerätename oder eingetragene Werte enthalten. Offene Zähler MUST sie beim Beenden schreiben.

#### Scenario: Ein Konto mit mehreren Sitzungen

- **GIVEN** ein freigeschaltetes Konto hat in den letzten 24 Stunden zwei App-Sitzungen genutzt, ein gesperrtes Konto eine
- **WHEN** die API die Summen schreibt
- **THEN** zählt „active_24h“ genau 1

#### Scenario: Zähler beginnen neu

- **GIVEN** `get_overview` wurde seit der letzten Zeile dreimal aufgerufen
- **WHEN** die API zweimal nacheinander Summen schreibt
- **THEN** nennt die erste Ausgabe die Anzahl 3, die zweite enthält keine Zeile für `get_overview`

#### Scenario: Datenbank nicht erreichbar

- **WHEN** die Abfrage der Konten scheitert
- **THEN** schreibt die API eine Warnung und die Zähler, und der nächste Durchlauf versucht es erneut

### Requirement: Feste Namen in Nutzungszählern

Nutzungszähler MUST nur Namen registrierter MCP-Tools und bekannter Sync-Operationen enthalten. Ein anderer vom Client gesendeter Name MUST als `unknown` zählen. Eine wiederholt gesendete, schon gespeicherte Mutation SHALL NOT erneut zählen.

#### Scenario: Unbekannte Operation

- **WHEN** ein Client eine Mutation mit einer unbekannten Operation sendet
- **THEN** zählt die API sie als `sync unknown invalid`, und der gesendete Text steht nicht im Log

### Requirement: Dashboard Gainer Nutzung

`deploy/grafana/gainer-usage.json` SHALL ein Grafana-Dashboard mit Loki-Datenquelle als Import-Input sein, das aktive Nutzer, Konten, gespeicherte Aktionen der App, Werkzeuge der KI-Assistenten, KI-Aufrufe mit Tokens und Strava-Exporte zeigt. Jede Abfrage MUST den Stream `service_name="gainer-api"` lesen und MUST NOT nach Korrelations-ID, Trace-ID oder Konto gruppieren. Alle Panels MUST in 26 Rasterzeilen passen.

#### Scenario: Import

- **GIVEN** ein Grafana mit einer Loki-Datenquelle und Logs der API
- **WHEN** der Betreiber die Datei importiert
- **THEN** zeigen die Kacheln die zuletzt geschriebenen Summen, und keine Abfrage meldet einen Fehler

### Requirement: Fehlerübersicht im API-Dashboard

`deploy/grafana/gainer-api.json` SHALL zusätzlich die Quote der 5xx-Antworten, den letzten API-Start, die Endpunkte mit den meisten Antworten ab Status 400 ohne 401 und die Zahl der Warnungen und Fehler je Kategorie zeigen, ohne Meldungstext.

#### Scenario: Keine 5xx-Antwort

- **GIVEN** Requests im Zeitraum, keiner davon mit Status 5xx
- **WHEN** das Dashboard geladen wird
- **THEN** zeigt die Fehlerquote 0 %
