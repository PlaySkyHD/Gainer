## MODIFIED Requirements

### Requirement: Release bündelt App-Notes in den Build
`validate` SHALL aus dem Draft nur „Neu und verbessert“, „Fehlerbehebungen“ und „KI-Assistenten“ in dieser Reihenfolge ohne Marker, HTML-Kommentare und Inline-Auszeichnung als einzeiliges JSON `app_notes` samt `has_app_notes` liefern. `ios` SHALL es an `mobile.yml` geben; `signed-ipa` SHALL es nur bei nicht leerem Input als Asset schreiben und bei ungültigem JSON oder anderer Version abbrechen.

#### Scenario: Release mit Notes
- **GIVEN** ein Draft `v0.3.0` mit „Neu und verbessert“, „Fehlerbehebungen“, „KI-Assistenten“ und „Intern“
- **WHEN** `Release` läuft
- **THEN** enthält der Build `release_notes.json` mit Version `0.3.0` und nur den drei nutzersichtbaren Abschnitten, „KI-Assistenten“ nach „Fehlerbehebungen“, und der TestFlight-Text enthält dieselben Abschnitte

#### Scenario: Release nur mit KI-Assistenten
- **GIVEN** der Draft hat nur die Abschnitte „KI-Assistenten“ und „Intern“
- **WHEN** `validate` läuft
- **THEN** ist `has_app_notes` `true` und `sections` enthält nur „KI-Assistenten“

#### Scenario: Release nur mit Intern
- **GIVEN** der Draft hat nur den Abschnitt „Intern“
- **WHEN** `validate` läuft
- **THEN** ist `has_app_notes` `false`, `sections` ist leer, und die App zeigt kein Sheet

#### Scenario: Build ohne Release
- **GIVEN** ein manueller `mobile.yml`-Lauf oder ein PR-Build
- **WHEN** die App gebaut wird
- **THEN** bleibt die eingecheckte Datei `{}`

#### Scenario: Notes passen nicht zur Version
- **GIVEN** der Input `release_notes` ist kein gültiges JSON oder nennt eine andere Version als `APP_MARKETING_VERSION`
- **WHEN** `signed-ipa` läuft
- **THEN** schlägt der Job vor dem Build fehl
