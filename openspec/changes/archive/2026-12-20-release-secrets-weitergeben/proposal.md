## Why

Seit #938 gibt `release.yml` den aufgerufenen Workflows `deploy.yml` und `mobile.yml` keine Secrets mehr weiter, `testflight-refresh.yml` dem Workflow `mobile.yml` ebenfalls nicht. GitHub löst nicht weitergegebene Secrets im aufgerufenen Workflow still als leeren String auf, auch Environment-Secrets. Der Release v0.7.0 brach deshalb beim Backend-Rollout ab, weil `VPS_HOST` und `VPS_USER` leer waren (#1133).

## What Changes

- `deploy.yml` deklariert unter `on.workflow_call.secrets` `VPS_HOST`, `VPS_USER`, `VPS_SSH_KEY` und `VPS_KNOWN_HOSTS` als Pflicht. Dann meldet actionlint jeden Aufrufer, der sie nicht weitergibt.
- `release.yml` gibt die vier VPS-Secrets an `backend` und die acht Signing- und App-Store-Connect-Secrets an `ios` namentlich weiter.
- `testflight-refresh.yml` gibt dieselben acht Secrets an `mobile.yml` weiter.
- Der Kommentar in `mobile.yml` beschreibt die Weitergabe richtig.
- `secrets: inherit` wird nicht wieder eingeführt: Jeder aufgerufene Workflow bekommt nur die Secrets, die er liest, und zizmor bleibt ohne Ausnahme grün.

Non-Goals: Secrets oder Environments selbst ändern, `ci.yml` ändern (gibt weiterhin nur `SONAR_TOKEN` weiter), Ablauf des manuellen `Deploy production`.

Security: Die Weitergabe bleibt minimal. Jeder Aufruf nennt nur die Secrets, die der aufgerufene Workflow tatsächlich liest. Die Werte bleiben in den Environments `production` und `ios-beta`. Keine Breaking Changes, keine API- oder Datenmodelländerung.

Phase: Betrieb (Release-Prozess).

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung, dass Release und TestFlight-Erneuerung den aufgerufenen Workflows ihre Secrets weitergeben.

## Impact

`.github/workflows/deploy.yml`, `.github/workflows/release.yml`, `.github/workflows/testflight-refresh.yml` und `.github/workflows/mobile.yml` (nur der Kommentar).
