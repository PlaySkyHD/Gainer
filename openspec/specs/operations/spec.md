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
