## Why

Ein Deploy startete den Migrator, ohne vorher ein Backup anzulegen. `rollback()` in `deploy-release.sh` setzt nur Images und `deployment.env` zurück, nicht die Daten. Scheitert eine Migration mitten im Lauf oder verändert sie Daten falsch, ist die letzte Sicherung bis zu einen Tag alt (#532).

## What Changes

- Migrator: Prüfmodus `--check-pending` (`PendingMigrationCheck` in `Gainer.Infrastructure.Persistence`). Er wendet nichts an, gibt nur die fehlenden Migrations-IDs aus und endet mit 0 (nichts ausstehend), 3 (ausstehend) oder einem anderen Code bei Fehlern. Ohne Schalter bleibt der Migrator unverändert.
- `deploy-release.sh`: Nach `pull` und vor `up` läuft der Prüfmodus des neuen Images. Bei Exit 3 läuft ein Backup mit Tag `pre-migration`. Scheitern Prüfung oder Backup, bricht der Deploy über den vorhandenen `ERR`-Trap ab. Notfall-Schalter `GAINER_SKIP_PRE_MIGRATION_BACKUP=1` in `/etc/gainer/deployment.env`, nur von Hand gesetzt, mit Warnung im Log.
- `backup.sh`: optionales `BACKUP_EXTRA_TAG` (`^[a-z0-9-]{1,32}$`, sonst Exit 64 vor dem Dump), außerdem `--retry-lock 10m` für Repository-Prüfung, `backup` und `forget`.
- `deploy.yml`: Der Deploy-Job hat 30 statt 15 Minuten Timeout.
- Prüfungen: `PendingMigrationCheckTests`, ein erweiterter Restore-Drill und das neue `scripts/Test-DeployReleasePreMigration.sh` im Workflow `backup-drill.yml`.
- Runbook: Ablauf, Tag, Notfall-Schalter und Restore eines Vor-Migrations-Snapshots.

Non-Goals:
- Überwachung des Backup-Alters.
- Automatischer Daten-Rollback (Restore) nach einer gescheiterten Migration.
- Workflow-Input für den Notfall-Schalter.

Security:
- Der Prüfmodus gibt nur Migrations-IDs aus, keine Daten.
- Kein neuer Endpunkt, keine neuen Secrets.
- Der Schalter lässt sich nur auf dem VPS setzen.

Breaking Changes: keine. API, App, Datenmodell und Sync sind nicht betroffen. Der Change betrifft nur Betrieb und Deploy (keine Phase der Kernjourney).

## Capabilities

### New Capabilities

### Modified Capabilities
- operations: Backup vor ausstehenden Migrationen im Deploy, Prüfmodus des Migrators, Zusatz-Tag und Warten auf Locks im Backup; der Restore-Drill prüft das mit.
