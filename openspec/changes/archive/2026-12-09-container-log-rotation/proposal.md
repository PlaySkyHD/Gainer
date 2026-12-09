# Proposal: Begrenzte Container-Logs

## Why

`deploy/compose.yaml` setzt für keinen Service eine Logging-Konfiguration. Docker schreibt damit `json-file`-Logs ohne Größenbegrenzung. Beim Vorfall am 2026-12-09 lief Postgres bei voller Platte in eine Crash-Schleife und schrieb mehrmals pro Sekunde Logzeilen in ein unbegrenztes Log. Unbegrenzte Logs sind neben alten Images (#794) ein zweiter Weg zur vollen Platte (#795).

## What Changes

- `deploy/compose.yaml` erhält die Erweiterung `x-logging` mit Anker: Treiber `json-file`, `max-size: 10m`, `max-file: 5`. Alle fünf Services (`postgres`, `migrator`, `api`, `edge`, `backup`) übernehmen sie. Obergrenze 50 MB je Container; `docker compose logs` funktioniert weiter.
- `scripts/Test-DeploymentTopology.ps1` prüft für jeden Service im gerenderten Compose-Modell Treiber `json-file`, `max-size` und `max-file`. Ein Service ohne Rotation lässt die CI scheitern.
- `deploy/RUNBOOK.md` nennt die Obergrenze und die einmalige Neuerstellung aller Container beim ersten Deploy danach.

## Capabilities

### Modified Capabilities

- `operations`: neue Anforderung „Begrenzte Container-Logs“.

## Impact

- `deploy/compose.yaml`, `scripts/Test-DeploymentTopology.ps1`, `deploy/RUNBOOK.md`.
- Der erste Deploy danach erstellt alle laufenden Container neu, auch `postgres` (kurzer Neustart innerhalb von `up -d --wait`, abgesichert durch Health-Check und Rollback; Volumes bleiben).
