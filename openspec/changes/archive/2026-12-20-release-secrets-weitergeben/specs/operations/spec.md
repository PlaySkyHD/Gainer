## ADDED Requirements

### Requirement: Aufgerufene Workflows erhalten ihre Secrets

Ruft `Release` oder `TestFlight refresh` einen anderen Workflow des Repositorys auf, MUST der Aufruf jedes Secret, das der aufgerufene Workflow liest, namentlich weitergeben, auch wenn es nur im Environment `production` oder `ios-beta` liegt. `secrets: inherit` MUST NOT verwendet werden. Der Deploy-Workflow MUST seine VPS-Secrets als Pflicht deklarieren, damit die statische Prüfung einen Aufruf ohne sie ablehnt.

#### Scenario: Release-Deploy bekommt die VPS-Secrets
- **GIVEN** die VPS-Secrets liegen nur im Environment `production`
- **WHEN** `Release` den Deploy-Workflow aufruft
- **THEN** der Rollout-Job erhält `VPS_HOST`, `VPS_USER`, `VPS_SSH_KEY` und `VPS_KNOWN_HOSTS` mit ihren Werten

#### Scenario: Aufruf ohne Pflicht-Secret wird statisch abgelehnt
- **GIVEN** ein Aufruf des Deploy-Workflows gibt ein VPS-Secret nicht weiter
- **WHEN** `scripts/lint.sh` läuft
- **THEN** actionlint meldet das fehlende Pflicht-Secret und der Lint schlägt fehl
