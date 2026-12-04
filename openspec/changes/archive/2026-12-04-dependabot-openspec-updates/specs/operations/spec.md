## ADDED Requirements

### Requirement: Dependabot aktualisiert die OpenSpec-CLI regelmäßig
`.github/dependabot.yml` SHALL einen `npm`-Eintrag für `/tools/openspec` mit monatlichem Intervall enthalten. Minor- und Patch-Updates SHALL in einer Gruppe gebündelt sein; Major-Updates SHALL als eigener PR erscheinen und SHALL NOT per `ignore` ausgeschlossen sein. Ein Offline-Test SHALL das prüfen.

#### Scenario: Eintrag vorhanden
- **GIVEN** die aktuelle `.github/dependabot.yml`
- **WHEN** der Test läuft
- **THEN** findet er den `npm`-Eintrag für `/tools/openspec` mit `interval: monthly` und einer Gruppe mit `update-types: [minor, patch]` und besteht

#### Scenario: Major ausgeschlossen oder Eintrag fehlt
- **GIVEN** der Eintrag fehlt, hat ein anderes Intervall, bündelt auch `major` oder schließt Majors per `ignore` aus
- **WHEN** der Test läuft
- **THEN** schlägt er mit dem verletzten Punkt in der Meldung fehl
