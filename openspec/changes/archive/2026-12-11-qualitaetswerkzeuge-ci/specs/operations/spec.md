## MODIFIED Requirements

### Requirement: Lokaler Restore-Drill ohne Cloud
`scripts/Test-BackupRestoreDrill.sh` SHALL Backup, Retention, Restore, Restore-Guards, abgelehnte Repositories und Tags, den Vor-Migrations-Snapshot und `migrator --check-pending` in Docker gegen einen lokalen S3-Emulator prüfen, ohne Cloud und mit je Lauf erzeugten Test-Secrets. Der Job `backup` von `ci.yml` SHALL ihn, `Test-DeployReleasePreMigration.sh` und `systemd-analyze verify` bei Änderungen an `deploy/**`, Migrationen oder Migrator ausführen, außerdem im wöchentlichen Lauf von `ci.yml`.

#### Scenario: Änderung an Migrationen
- **GIVEN** ein Pull Request ändert eine Datei unter `src/Gainer.Infrastructure/Persistence/Migrations/`
- **WHEN** die CI läuft
- **THEN** läuft der Restore-Drill gegen den S3-Emulator und schlägt bei abweichenden Zeilenzahlen fehl.

#### Scenario: Änderung am Drill selbst
- **GIVEN** ein Pull Request oder Push auf main ändert `scripts/Test-BackupRestoreDrill.sh`, `scripts/Test-DeployReleasePreMigration.sh` oder `ci.yml`
- **WHEN** die CI läuft
- **THEN** laufen Drill, Kontrollflusstest und `systemd-analyze verify`; `ci.yml` lässt sich zusätzlich manuell starten und führt dann alle Jobs aus.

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

### Requirement: Manueller Upload weist der externen TestFlight-Gruppe zu

Ein manueller Upload über „Mobile CI“ von `main` MUST nach erfolgreichem `signed-ipa` den Build über den Job `testflight-external` genauso zuweisen und einreichen, solange das Input `distribute_external` (Standard `true`) nicht abgeschaltet ist. Aufrufe aus „Release“ oder „TestFlight refresh“ sowie Push und Pull Request MUST NOT diesen Job erreichen.

#### Scenario: Manueller Upload mit Standard
- **GIVEN** ein Dispatch von „Mobile CI“ auf `main` mit `upload_testflight` true und `distribute_external` auf seinem Standard
- **WHEN** `signed-ipa` erfolgreich hochgeladen hat
- **THEN** weist `testflight-external` den Build mit dessen Version und Build-Nummer der Gruppe zu und reicht ihn ein

#### Scenario: Manueller Upload ohne Zuweisung
- **GIVEN** ein Dispatch von „Mobile CI“ mit `upload_testflight` true und `distribute_external` false
- **WHEN** `signed-ipa` erfolgreich hochgeladen hat
- **THEN** läuft `testflight-external` nicht

#### Scenario: Aufruf aus Release oder Erneuerung
- **GIVEN** „Release“ oder „TestFlight refresh“ ruft „Mobile CI“ mit `upload_testflight` auf, ohne `distribute_external` zu setzen
- **WHEN** `signed-ipa` erfolgreich hochgeladen hat
- **THEN** läuft `testflight-external` in „Mobile CI“ nicht; die Zuweisung übernimmt der aufrufende Workflow

#### Scenario: Push oder Pull Request
- **GIVEN** ein Push auf `main` oder ein Pull Request ruft „Mobile CI“ über `ci.yml` auf
- **WHEN** der Lauf seine Jobs bestimmt
- **THEN** erreicht er weder `signed-ipa` noch `testflight-external`
