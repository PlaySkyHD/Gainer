# operations Specification

## Purpose
Betrieb, Deploy, Backup, CI und lokale Entwicklungsumgebung von Gainer: wie Daten gesichert und isoliert wiederhergestellt werden, wie die CI das prüft und welche Betriebsdienste der Entwicklungs-AppHost nachbildet. Die Capability wächst mit jeder Änderung in diesen Bereichen.

## Requirements

### Requirement: Verschlüsselte Backups ausschließlich in S3-kompatiblem Speicher
Der Backup-Job SHALL Datenbank-Dump und Data-Protection-Schlüssel als restic-Snapshots ablegen, clientseitig mit dem restic-Passwort verschlüsselt, in einem S3-kompatiblen Bucket. `backup.sh` und `restore.sh` SHALL jedes `RESTIC_REPOSITORY` außer `s3:` mit Exit 64 und einem Hinweis auf das `s3:`-Backend ablehnen, auch `azure:` und `rclone:`. Die S3-Schlüssel SHALL aus Secret-Dateien gelesen und nur als Umgebungsvariablen an restic übergeben werden.

#### Scenario: Nicht-S3-Repository wird abgelehnt
- **GIVEN** `RESTIC_REPOSITORY` ist `azure:gainer-backups:/vps` oder `rclone:remote:/vps`
- **WHEN** der Backup-Container startet
- **THEN** endet `backup.sh` mit Exit 64, die Meldung nennt das `s3:`-Backend, und kein Snapshot entsteht.

#### Scenario: Backup in einen S3-Bucket
- **GIVEN** `RESTIC_REPOSITORY` beginnt mit `s3:` und die Secret-Dateien für restic-Passwort und S3-Schlüssel sind vorhanden
- **WHEN** `backup.sh` läuft
- **THEN** initialisiert es ein fehlendes Repository und legt einen verschlüsselten Snapshot mit `database.dump` und `persistent-keys.tar.gz` an.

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

### Requirement: Tägliches Backup mit fester Retention-Gruppe
Ein systemd-Timer SHALL das Backup täglich um 03:30 mit bis zu 15 Minuten zufälliger Verzögerung starten und einen verpassten Lauf nach dem Hochfahren nachholen. Der Service SHALL das Compose-File über `/srv/gainer/current` lesen und so immer das aktive Release sichern. Jeder Snapshot SHALL den festen restic-Host `gainer-vps` tragen; die Retention SHALL über diesen Host gruppieren und standardmäßig 7 tägliche, 5 wöchentliche und 12 monatliche Snapshots behalten.

#### Scenario: Mehrere Backups am selben Tag
- **GIVEN** drei Backups laufen am selben Tag in jeweils neuen Containern
- **WHEN** die Retention nach dem dritten Lauf greift
- **THEN** tragen alle Snapshots den Host `gainer-vps`, und der abgelaufene mittlere Snapshot wird entfernt.

#### Scenario: Verpasster Lauf
- **GIVEN** der Host war um 03:30 ausgeschaltet
- **WHEN** er wieder startet
- **THEN** holt der Timer das Backup nach.

### Requirement: Wiederherstellung nur in eine getrennte Datenbank
`restore.sh` SHALL ausschließlich in die Datenbank aus `RESTORE_DATABASE` (Standard `gainer_restore`) wiederherstellen, nie in die Quelldatenbank aus `PGDATABASE`. Bei leerem oder ungültigem Ziel, beim Ziel gleich Quelle und bei PostgreSQL-Systemdatenbanken SHALL es ohne Änderung mit Exit 64 abbrechen. Nach dem Restore SHALL es die Kerntabellen zählen und die letzte Migration ausgeben.

#### Scenario: Ungültiges oder gefährliches Ziel
- **GIVEN** `RESTORE_DATABASE` ist die Quelldatenbank, leer, `x;drop`, `postgres`, `template0`, `template1` oder `Gainer`
- **WHEN** `restore.sh` läuft
- **THEN** endet es mit Exit 64, und die Quelldatenbank bleibt unverändert.

#### Scenario: Unzulässige Zielnamen
- **GIVEN** `RESTORE_DATABASE` enthält andere Zeichen als Kleinbuchstaben, Ziffern und Unterstriche, beginnt mit einer Ziffer oder ist länger als 63 Zeichen
- **WHEN** `restore.sh` läuft
- **THEN** endet es mit Exit 64, bevor es das Repository oder die Datenbank anspricht.

#### Scenario: Restore in getrennte Datenbank
- **GIVEN** ein Snapshot liegt im Repository und `RESTORE_DATABASE` ist ein gültiger, eigener Name
- **WHEN** `restore.sh` läuft
- **THEN** legt es die Datenbank bei Bedarf an, stellt den Dump wieder her, und die Zeilenzahlen der Kerntabellen entsprechen der Quelle zum Backup-Zeitpunkt.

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

### Requirement: S3-Emulator im Entwicklungs-AppHost
Der Entwicklungs-AppHost SHALL denselben S3-Emulator wie der Drill als Ressource `backup-storage` modellieren: SeaweedFS per Digest gepinnt, mit den Endpunkten `s3` und `console`, dem Bucket `gainer-backups`, dem Zugriffsschlüssel `gainer-dev`, einem generierten geheimen Parameter `backup-storage-secret-key` und einem persistenten Volume. Emulator-Schlüssel und HTTP-Endpunkt SHALL nie für Produktion verwendet werden.

#### Scenario: AppHost-Topologie
- **GIVEN** der Entwicklungs-AppHost wird gebaut
- **WHEN** die Topologie geprüft wird
- **THEN** enthält sie `backup-storage` mit dem SeaweedFS-Image und die Endpunkte `s3` und `console`.

#### Scenario: Produktionskonfiguration
- **GIVEN** das Produktions-Backup wird eingerichtet
- **WHEN** `RESTIC_REPOSITORY` und die S3-Schlüssel gesetzt werden
- **THEN** zeigen sie auf den privaten Produktions-Bucket, nie auf den Emulator oder `gainer-dev`.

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

### Requirement: Drill-Images je Lauf
`scripts/Test-BackupRestoreDrill.sh` SHALL Backup- und Migrator-Image unter Tags je Lauf bauen und nutzen und diese Tags beim Beenden entfernen, damit parallele Läufe aus mehreren Worktrees nicht das Image eines anderen Laufs prüfen.

#### Scenario: Parallele Läufe aus zwei Worktrees
- **GIVEN** zwei Worktrees mit unterschiedlichem `deploy/scripts/backup.sh` starten den Drill gleichzeitig auf demselben Docker-Host
- **WHEN** beide Läufe ihre Images bauen und die Backup-Container starten
- **THEN** prüft jeder Lauf das Image aus seinem eigenen Build, und nach dem Ende existieren die Tags des Laufs nicht mehr.
