# Spec Delta

## ADDED Requirements

### Requirement: Repository-Prüfung vor dem Backup
Der Backup-Job SHALL das restic-Repository vor dem Datenbank-Dump ohne Lock und mit einer Zeitgrenze von 60 Sekunden prüfen und die Meldungen von restic ausgeben. Er SHALL `restic init` nur ausführen, wenn restic meldet, dass das Repository nicht existiert (Exit-Code 10). Bei jedem anderen Fehler oder bei Zeitüberschreitung SHALL der Job ohne `restic init` mit einem Exit-Code ungleich 0 abbrechen.

#### Scenario: Nicht existierender Bucket
- **GIVEN** `RESTIC_REPOSITORY` zeigt auf einen Bucket, den es nicht gibt, etwa weil die Bucket-ID statt des Namens eingetragen ist
- **WHEN** `backup.sh` läuft
- **THEN** endet es nach höchstens etwa einer Minute mit einem Exit-Code ungleich 0, die Ausgabe enthält die Meldung von restic, und der Bucket wird nicht angelegt.

#### Scenario: Leeres, erreichbares Ziel
- **GIVEN** der Bucket existiert, enthält aber noch kein Repository
- **WHEN** `backup.sh` läuft
- **THEN** legt es das Repository mit `restic init` an und sichert.

#### Scenario: Bestehendes Repository
- **GIVEN** das Repository existiert bereits
- **WHEN** `backup.sh` läuft
- **THEN** sichert es ohne `restic init`.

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

### Requirement: Zusatz-Tag und Warten auf Locks im Backup
`backup.sh` SHALL ein optionales `BACKUP_EXTRA_TAG` akzeptieren, das `^[a-z0-9-]{1,32}$` erfüllt, und den Snapshot dann zusätzlich zu `gainer-vps` damit taggen. Host und `forget`-Filter SHALL gleich bleiben, sodass getaggte Snapshots der normalen Retention unterliegen. Einen ungültigen Wert SHALL es vor jedem Dump mit Exit 64 ablehnen. Die Repository-Prüfung SHALL ohne Lock lesen; `restic backup` und `restic forget` SHALL bis zu 10 Minuten auf einen fremden Lock warten.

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
- **THEN** besteht die Repository-Prüfung ohne Lock, ohne das Repository neu anlegen zu wollen, und `restic backup` sowie `restic forget` warten bis zu 10 Minuten auf den Lock, statt zu scheitern.
