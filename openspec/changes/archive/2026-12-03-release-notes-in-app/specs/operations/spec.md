## ADDED Requirements

### Requirement: Release bündelt App-Notes in den Build
`validate` SHALL aus dem Draft nur „Neu und verbessert“ und „Fehlerbehebungen“ ohne Marker, HTML-Kommentare und Inline-Auszeichnung als einzeiliges JSON `app_notes` samt `has_app_notes` liefern. `ios` SHALL es an `mobile.yml` geben; `signed-ipa` SHALL es nur bei nicht leerem Input als Asset schreiben und bei ungültigem JSON oder anderer Version abbrechen.

#### Scenario: Release mit Notes
- **GIVEN** ein Draft `v0.3.0` mit „Neu und verbessert“, „Fehlerbehebungen“ und „Intern“
- **WHEN** `Release` läuft
- **THEN** enthält der Build `release_notes.json` mit Version `0.3.0` und nur den beiden Abschnitten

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

### Requirement: Release setzt What to Test in TestFlight
Hat das Release App-Notes, SHALL ein Job `testflight-notes` nach `ios` im Environment `ios-beta` den Klartext (höchstens 4000 Zeichen, gekürzt an ganzen Punkten) als „What to Test“ der primären Locale setzen, erst bei `VALID`, und zurücklesen. `publish` SHALL nicht von ihm abhängen. Schlüssel und Token SHALL in keiner Ausgabe erscheinen.

#### Scenario: Build wird verarbeitet
- **GIVEN** der Build ist zuerst `PROCESSING`, dann `VALID`
- **WHEN** `testflight-notes` läuft
- **THEN** wartet der Job, setzt den Text per PATCH der vorhandenen oder POST einer neuen Lokalisierung (bei 409 erneut lesen und PATCH) und prüft ihn durch Rücklesen

#### Scenario: Build ungültig oder Zeitüberschreitung
- **GIVEN** der Build wird `FAILED` oder `INVALID` oder ist nach 45 Minuten nicht `VALID`
- **WHEN** `testflight-notes` läuft
- **THEN** schlägt der Job fehl, Tag und Release werden trotzdem veröffentlicht, und das RUNBOOK beschreibt den Handweg

#### Scenario: Release ohne App-Notes
- **GIVEN** `has_app_notes` ist `false`
- **WHEN** der Release-Workflow läuft
- **THEN** wird `testflight-notes` übersprungen
