## MODIFIED Requirements

### Requirement: Lokaler Restore-Drill ohne Cloud
`scripts/Test-BackupRestoreDrill.sh` SHALL Backup, Retention, Restore, Restore-Guards, abgelehnte Repositories und Tags, den Vor-Migrations-Snapshot und `migrator --check-pending` in Docker gegen einen lokalen S3-Emulator prüfen, ohne Cloud und mit je Lauf erzeugten Test-Secrets. Er SHALL Backup- und Migrator-Image unter Tags je Lauf bauen und nutzen und diese Tags beim Beenden entfernen, damit parallele Läufe aus mehreren Worktrees nicht das Image eines anderen Laufs prüfen. `backup-drill.yml` SHALL ihn, `Test-DeployReleasePreMigration.sh` und `systemd-analyze verify` bei Änderungen an `deploy/**`, Migrationen oder Migrator ausführen, außerdem wöchentlich.

#### Scenario: Änderung an Migrationen
- **GIVEN** ein Pull Request ändert eine Datei unter `src/Gainer.Infrastructure/Persistence/Migrations/`
- **WHEN** die CI läuft
- **THEN** läuft der Restore-Drill gegen den S3-Emulator und schlägt bei abweichenden Zeilenzahlen fehl.

#### Scenario: Änderung am Drill selbst
- **GIVEN** ein Pull Request oder Push auf main ändert `scripts/Test-BackupRestoreDrill.sh`, `scripts/Test-DeployReleasePreMigration.sh` oder `backup-drill.yml`
- **WHEN** die CI läuft
- **THEN** laufen Drill, Kontrollflusstest und `systemd-analyze verify`; der Workflow lässt sich zusätzlich manuell starten.

#### Scenario: Nicht existierender Bucket im Drill
- **GIVEN** der Drill startet den Backup-Container mit einem Bucket, den der Emulator nicht kennt
- **WHEN** `backup.sh` läuft
- **THEN** prüft der Drill Exit ungleich 0 innerhalb von 120 Sekunden, die Meldung von restic in der Ausgabe, keine Secrets in der Ausgabe und dass der Bucket nicht angelegt wurde.

#### Scenario: Wöchentlicher Lauf
- **GIVEN** keine Änderung an Deploy-Dateien
- **WHEN** der wöchentliche Zeitplan auslöst
- **THEN** läuft der Drill und zeigt Änderungen an Emulator- oder restic-Release ohne Deploy-Änderung.

#### Scenario: Änderung am Migrator
- **GIVEN** ein Pull Request ändert `src/Gainer.Migrator/` oder `PendingMigrationCheck.cs`
- **WHEN** die CI läuft
- **THEN** prüft der Drill `migrator --check-pending` gegen eine leere und eine migrierte Datenbank.

#### Scenario: Parallele Läufe aus zwei Worktrees
- **GIVEN** zwei Worktrees mit unterschiedlichem `deploy/scripts/backup.sh` starten den Drill gleichzeitig auf demselben Docker-Host
- **WHEN** beide Läufe ihre Images bauen und die Backup-Container starten
- **THEN** prüft jeder Lauf das Image aus seinem eigenen Build, und nach dem Ende existieren die Tags des Laufs nicht mehr.
