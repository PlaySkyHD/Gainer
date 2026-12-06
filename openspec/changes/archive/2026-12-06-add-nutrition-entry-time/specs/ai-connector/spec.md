# ai-connector

## ADDED Requirements

### Requirement: Uhrzeit von Ernährungseinträgen über MCP

`get_nutrition_days` und die Ergebnisse der Ernährungs-Schreib-Tools SHALL je Eintrag `localTime` („HH:mm“) liefern. `log_food` SHALL ein optionales `time` („HH:mm“) annehmen; ohne Angabe MUST es für heute die aktuelle Zeit der Server-Zeitzone und für andere Tage die Standardzeit der Mahlzeit setzen. Eine ungültige Zeit MUST abgewiesen werden. `update_nutrition_entry` SHALL die Uhrzeit nach Bestätigung ändern können; andere Einträge behalten ihre Uhrzeit.

#### Scenario: Ohne Zeit für heute
- **GIVEN** es ist 10:05 in der Server-Zeitzone
- **WHEN** die verbundene App von Nutzer A `log_food` ohne `time` für heute aufruft
- **THEN** trägt der Eintrag 10:05 und `get_nutrition_days` liefert `localTime` „10:05“ nur für Nutzer A

#### Scenario: Mit Zeit
- **WHEN** die verbundene App `log_food` mit `time` „07:45“ aufruft
- **THEN** trägt der Eintrag 07:45

#### Scenario: Ungültige Zeit
- **WHEN** die verbundene App `log_food` mit `time` „25:00“ aufruft
- **THEN** meldet das Tool einen Fehler und schreibt nichts
