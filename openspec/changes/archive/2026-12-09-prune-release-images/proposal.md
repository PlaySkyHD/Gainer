# Proposal: Alte Release-Images nach dem Deploy entfernen

## Why

Jeder Deploy zieht neue Images für api, migrator, edge und backup auf den VPS, aber kein Schritt entfernt alte Tags. Am 2026-12-09 war das Root-Dateisystem dadurch voll, Postgres lief in eine Crash-Schleife (`No space left on device`), `/health/ready` lieferte 503 und der App-Sync fiel aus (#794).

## What Changes

- `deploy/scripts/deploy-release.sh` entfernt nach erfolgreichem Health-Check und Umschalten von `current` die Tags der Gainer-Repositories `<namespace>/gainer-*`, die weder zum aktuellen noch zum vorherigen Release gehören. Ohne `-f`, ohne Volumes, ohne globales Prune und ohne fremde Repositories.
- Ein Fehler beim Aufräumen ergibt eine `WARNING`-Zeile; der Deploy bleibt erfolgreich. Im Rollback-Pfad wird nichts entfernt.
- `scripts/Test-DeployReleasePreMigration.sh` prüft Erfolg, fehlschlagendes Entfernen und gescheiterten Deploy.
- `deploy/RUNBOOK.md` beschreibt Aufbewahrung, Rollback-Folgen und das Vorgehen bei voller Platte.

## Capabilities

### Modified Capabilities

- `operations`: neue Anforderung „Alte Release-Images nach dem Deploy entfernen“.

## Impact

- `deploy/scripts/deploy-release.sh`, `scripts/Test-DeployReleasePreMigration.sh`, `deploy/RUNBOOK.md`.
- Ein Rollback um mehr als ein Release zieht die Images wieder aus GHCR.
