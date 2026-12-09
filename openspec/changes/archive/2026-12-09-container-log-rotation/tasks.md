# Tasks

## 1. Compose und Prüfung

- [x] 1.1 `deploy/compose.yaml`: Erweiterung `x-logging` mit Anker `default_logging` (`json-file`, `max-size: "10m"`, `max-file: "5"`) und `logging: *default_logging` an `postgres`, `migrator`, `api`, `edge`, `backup`. Prüfung: `docker compose -f deploy/compose.yaml --profile operations config --quiet` mit Dummy-Env des Topologie-Skripts; gerendertes JSON zeigt die Rotation an allen fünf Services.
- [x] 1.2 `scripts/Test-DeploymentTopology.ps1`: für jeden Service `logging.driver = json-file`, `options.max-size = 10m` und `options.max-file = 5` verlangen, sonst Fehler mit Servicenamen. Prüfung: CI-Job in `ci.yml`; lokal mit pwsh gegen das gerenderte JSON: grün mit Rotation, rot für einen Service ohne `logging` und für abweichendes `max-file`.

## 2. Runbook und Validierung

- [x] 2.1 `deploy/RUNBOOK.md`: im Abschnitt „Release images and full disk“ die Obergrenze (10 MB × 5 je Container) und die einmalige Neuerstellung aller Container beim ersten Deploy danach ergänzen, ohne den bestehenden Text zu ersetzen. Prüfung: Lesen des Abschnitts.
- [x] 2.2 `openspec validate container-log-rotation --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
