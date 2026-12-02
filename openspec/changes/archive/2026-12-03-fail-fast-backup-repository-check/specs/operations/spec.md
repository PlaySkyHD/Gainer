# Spec Delta

## ADDED Requirements

### Requirement: Repository-Prüfung vor dem Backup
Der Backup-Job SHALL das restic-Repository vor dem Datenbank-Dump mit einer Zeitgrenze von 60 Sekunden prüfen und die Meldungen von restic ausgeben. Er SHALL `restic init` nur ausführen, wenn restic meldet, dass das Repository nicht existiert (Exit-Code 10). Bei jedem anderen Fehler oder bei Zeitüberschreitung SHALL der Job ohne `restic init` mit einem Exit-Code ungleich 0 abbrechen.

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
`scripts/Test-BackupRestoreDrill.sh` SHALL Backup, Retention, Restore, Restore-Guards, die Ablehnung von Nicht-S3-Repositories und den schnellen Abbruch bei nicht existierendem Bucket in Docker gegen einen lokalen S3-Emulator prüfen, ohne Cloud-Zugang und mit je Lauf erzeugten Test-Secrets. Der Workflow `backup-drill.yml` SHALL den Drill und `systemd-analyze verify` der Backup-Units bei Änderungen unter `deploy/**` und an Migrationen ausführen, außerdem wöchentlich.

#### Scenario: Änderung an Migrationen
- **GIVEN** ein Pull Request ändert eine Datei unter `src/Gainer.Infrastructure/Persistence/Migrations/`
- **WHEN** die CI läuft
- **THEN** läuft der Restore-Drill gegen den S3-Emulator und schlägt bei abweichenden Zeilenzahlen fehl.

#### Scenario: Änderung am Drill selbst
- **GIVEN** ein Pull Request oder Push auf main ändert `scripts/Test-BackupRestoreDrill.sh` oder `backup-drill.yml`
- **WHEN** die CI läuft
- **THEN** laufen Drill und `systemd-analyze verify`; der Workflow lässt sich zusätzlich manuell starten.

#### Scenario: Nicht existierender Bucket im Drill
- **GIVEN** der Drill startet den Backup-Container mit einem Bucket, den der Emulator nicht kennt
- **WHEN** `backup.sh` läuft
- **THEN** prüft der Drill Exit ungleich 0 innerhalb von 120 Sekunden, die Meldung von restic in der Ausgabe, keine Secrets in der Ausgabe und dass der Bucket nicht angelegt wurde.

#### Scenario: Wöchentlicher Lauf
- **GIVEN** keine Änderung an Deploy-Dateien
- **WHEN** der wöchentliche Zeitplan auslöst
- **THEN** läuft der Drill und zeigt Änderungen an Emulator- oder restic-Release ohne Deploy-Änderung.
