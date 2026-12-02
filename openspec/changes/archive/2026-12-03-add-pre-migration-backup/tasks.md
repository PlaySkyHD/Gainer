## 1. Migrator

- [x] 1.1 `PendingMigrationCheck` mit `RunAsync` (IDs je Zeile, Exit 0/3) und `TryTakeSwitch`; `Program.cs` ruft im Prüfmodus nur die Klasse auf und schreibt Logs nach stderr. Prüfender Test: `PendingMigrationCheckTests` (leere DB: alle IDs, Exit 3, keine Tabellen und Schemas; migrierte DB: Exit 0, keine Ausgabe, History unverändert; teilweise migriert: nur die fehlende ID; Schalter-Entfernung). Vor der Umsetzung rot.

## 2. Backup

- [x] 2.1 `backup.sh`: `BACKUP_EXTRA_TAG` mit Prüfung vor dem Dump und `--retry-lock 10m` für Repository-Prüfung, `backup` und `forget`. Prüfender Test: Restore-Drill (ungültige Tags enden mit Exit 64, restic ≥ 0.16, genau ein `pre-migration`-Snapshot mit beiden Tags und Host `gainer-vps`).
- [x] 2.2 Restore-Drill ruft `migrator --check-pending` am gebauten Image auf (leer: Exit 3 und nur IDs, Schema unverändert; migriert: Exit 0). Prüfung: Drill grün.

## 3. Deploy

- [x] 3.1 `deploy-release.sh`: Prüfung nach `pull`, Backup bei Exit 3, Notfall-Schalter, Abbruch bei Fehler. Prüfender Test: `scripts/Test-DeployReleasePreMigration.sh` mit fünf Fällen; eine Mutationsprobe macht ihn rot. Dazu `shellcheck`.
- [x] 3.2 `backup-drill.yml` führt das Testskript aus, und die `paths` umfassen Migrator und `PendingMigrationCheck.cs`. `deploy.yml` hat 30 Minuten Timeout. Prüfung: Abgleich im Review, CI-Lauf des PR.

## 4. Doku und Validierung

- [x] 4.1 `deploy/RUNBOOK.md`: Ablauf, Tag, Notfall-Schalter, Restore mit `RESTIC_SNAPSHOT`, Drill-Beschreibung. Prüfung: Abgleich mit den Skripten im Review.
- [x] 4.2 `openspec validate --strict`, `dotnet format Gainer.slnx --verify-no-changes`; Change im selben PR archivieren und `openspec validate --specs --strict` grün.
