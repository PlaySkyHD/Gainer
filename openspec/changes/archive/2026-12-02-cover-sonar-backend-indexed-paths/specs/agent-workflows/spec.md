## ADDED Requirements

### Requirement: Backend-Sonar-Analyse für jede indexierte Datei
Der Workflow `sonar-backend.yml` SHALL für push und pull_request denselben `paths`-Filter verwenden, der jede versionierte, vom Backend-Scanner analysierte Datei außerhalb von `sonar.exclusions` abdeckt, einschließlich `.github/**`, `scripts/**` und `deploy/**`. Ein Offline-Test SHALL diese Abdeckung prüfen. Der Sonar-Lesehelfer SHALL Nichtbetroffenheit nur annehmen, wenn kein geänderter Pfad indexiert wird; fehlt die Analyse trotz indexierter Änderung, SHALL das Ergebnis `unknown` sein.

#### Scenario: PR ändert nur eine Composite Action
- **GIVEN** ein PR ändert nur `.github/actions/setup-flutter-linux/action.yml`
- **WHEN** GitHub die Workflows des PRs auswählt
- **THEN** läuft „Backend analysis“ und Sonar analysiert den PR-Head.

#### Scenario: Filter wird eingeengt
- **GIVEN** ein Change entfernt `deploy/**` aus dem `paths`-Filter
- **WHEN** der Agent `python3 -m unittest discover -s tests/skills` ausführt
- **THEN** schlägt `test_sonar_backend_paths` mit den nicht abgedeckten Dateien fehl.
