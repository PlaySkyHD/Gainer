## ADDED Requirements

### Requirement: Prüfmodus des Migrators für ausstehende Migrationen
Mit `--check-pending` SHALL der Migrator nichts anwenden und nichts anlegen, nur die fehlenden Migrations-IDs auf stdout ausgeben (eine pro Zeile, sonst nichts) und mit 0 (nichts ausstehend), 3 (ausstehend) oder bei Fehlern mit einem anderen Code ungleich 0 enden. Ohne Schalter SHALL er wie bisher migrieren.

#### Scenario: Leere Datenbank
- **GIVEN** eine leere Datenbank ohne Migrations-History
- **WHEN** `migrator --check-pending` läuft
- **THEN** endet er mit Exit 3, gibt alle Migrations-IDs in Anwendungsreihenfolge aus, und die Datenbank enthält danach weder Tabellen noch Gainer-Schemas.

#### Scenario: Vollständig migrierte Datenbank
- **GIVEN** eine Datenbank mit allen Migrationen
- **WHEN** `migrator --check-pending` läuft
- **THEN** endet er mit Exit 0, gibt nichts auf stdout aus, und die History bleibt unverändert.

#### Scenario: Teilweise migrierte Datenbank
- **GIVEN** in der History fehlt nur die neueste Migration
- **WHEN** `migrator --check-pending` läuft
- **THEN** endet er mit Exit 3 und gibt genau diese ID aus.

### Requirement: Backup vor ausstehenden Migrationen im Deploy
`deploy-release.sh` SHALL vor `up` den Prüfmodus des neuen Migrator-Images ausführen und nur bei Exit 3 ein Backup mit Tag `pre-migration` anlegen. Scheitern Backup oder Prüfung, SHALL der Deploy abbrechen und die vorherige Version weiterlaufen. Die Zeile `GAINER_SKIP_PRE_MIGRATION_BACKUP=1` in `/etc/gainer/deployment.env` SHALL das Backup mit Warnung überspringen. Der Deploy-Job SHALL 30 Minuten Timeout haben.

#### Scenario: Keine ausstehenden Migrationen
- **GIVEN** die Prüfung endet mit Exit 0
- **WHEN** `deploy-release.sh` läuft
- **THEN** läuft kein Backup, das Log meldet das Überspringen, und das neue Release startet.

#### Scenario: Ausstehende Migrationen
- **GIVEN** die Prüfung endet mit Exit 3 und der Notfall-Schalter ist nicht auf `1` gesetzt
- **WHEN** `deploy-release.sh` läuft
- **THEN** laufen nacheinander Prüfung, Backup mit Tag `pre-migration` und `up`.

#### Scenario: Backup scheitert
- **GIVEN** die Prüfung endet mit Exit 3 und das Backup scheitert
- **WHEN** `deploy-release.sh` läuft
- **THEN** endet es mit Fehler, `up` des neuen Release läuft nicht, und die vorherige Version wird wieder gestartet.

#### Scenario: Notfall-Schalter
- **GIVEN** die Prüfung endet mit Exit 3 und `GAINER_SKIP_PRE_MIGRATION_BACKUP=1` steht in der Env-Datei
- **WHEN** `deploy-release.sh` läuft
- **THEN** läuft kein Backup, das Log enthält eine Warnung, und das neue Release startet.

#### Scenario: Prüfung scheitert
- **GIVEN** die Prüfung endet mit einem anderen Code als 0 oder 3
- **WHEN** `deploy-release.sh` läuft
- **THEN** endet es mit Fehler, ohne Backup und ohne `up` des neuen Release.

### Requirement: Zusatz-Tag und Warten auf Locks im Backup
`backup.sh` SHALL ein optionales `BACKUP_EXTRA_TAG` akzeptieren, das `^[a-z0-9-]{1,32}$` erfüllt, und den Snapshot dann zusätzlich zu `gainer-vps` damit taggen. Host und `forget`-Filter SHALL gleich bleiben, sodass getaggte Snapshots der normalen Retention unterliegen. Einen ungültigen Wert SHALL es vor jedem Dump mit Exit 64 ablehnen. Repository-Prüfung, `restic backup` und `restic forget` SHALL bis zu 10 Minuten auf einen fremden Lock warten, statt zu scheitern.

#### Scenario: Vor-Migrations-Snapshot
- **GIVEN** `BACKUP_EXTRA_TAG=pre-migration`
- **WHEN** `backup.sh` läuft
- **THEN** gibt es genau einen Snapshot mit Tag `pre-migration`, und er trägt die Tags `gainer-vps` und `pre-migration` sowie den Host `gainer-vps`.

#### Scenario: Ungültiger Tag
- **GIVEN** `BACKUP_EXTRA_TAG` ist `a b`, `Pre-Migration`, `x;y` oder länger als 32 Zeichen
- **WHEN** `backup.sh` läuft
- **THEN** endet es mit Exit 64, bevor ein Dump entsteht.

#### Scenario: Gleichzeitiger Lauf
- **GIVEN** ein anderer Backup-Lauf hält gerade einen Lock auf dem Repository
- **WHEN** `backup.sh` startet
- **THEN** wartet es bis zu 10 Minuten auf den Lock, statt das Repository neu anlegen zu wollen oder zu scheitern.

## MODIFIED Requirements

### Requirement: Lokaler Restore-Drill ohne Cloud
`scripts/Test-BackupRestoreDrill.sh` SHALL Backup, Retention, Restore, Restore-Guards, abgelehnte Repositories und Tags, den Vor-Migrations-Snapshot und `migrator --check-pending` in Docker gegen einen lokalen S3-Emulator prüfen, ohne Cloud und mit je Lauf erzeugten Test-Secrets. `backup-drill.yml` SHALL ihn, `Test-DeployReleasePreMigration.sh` und `systemd-analyze verify` bei Änderungen an `deploy/**`, Migrationen oder Migrator ausführen, außerdem wöchentlich.

#### Scenario: Änderung an Migrationen
- **GIVEN** ein Pull Request ändert eine Datei unter `src/Gainer.Infrastructure/Persistence/Migrations/`
- **WHEN** die CI läuft
- **THEN** läuft der Restore-Drill gegen den S3-Emulator und schlägt bei abweichenden Zeilenzahlen fehl.

#### Scenario: Änderung am Drill selbst
- **GIVEN** ein Pull Request oder Push auf main ändert `scripts/Test-BackupRestoreDrill.sh`, `scripts/Test-DeployReleasePreMigration.sh` oder `backup-drill.yml`
- **WHEN** die CI läuft
- **THEN** laufen Drill, Kontrollflusstest und `systemd-analyze verify`; der Workflow lässt sich zusätzlich manuell starten.

#### Scenario: Wöchentlicher Lauf
- **GIVEN** keine Änderung an Deploy-Dateien
- **WHEN** der wöchentliche Zeitplan auslöst
- **THEN** läuft der Drill und zeigt Änderungen an Emulator- oder restic-Release ohne Deploy-Änderung.

#### Scenario: Änderung am Migrator
- **GIVEN** ein Pull Request ändert `src/Gainer.Migrator/` oder `PendingMigrationCheck.cs`
- **WHEN** die CI läuft
- **THEN** prüft der Drill `migrator --check-pending` gegen eine leere und eine migrierte Datenbank.
