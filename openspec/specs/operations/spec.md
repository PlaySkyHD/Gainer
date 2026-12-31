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

### Requirement: Lokale Secrets im Entwicklungs-AppHost
Der Entwicklungs-AppHost SHALL lokale Parameter aus den .NET-User-Secrets des Benutzers lesen. Dafür SHALL er eine feste `UserSecretsId` tragen und lokal in der Umgebung `Development` starten. Das Repository SHALL keine Werte dieser Secrets enthalten.

#### Scenario: Kontaktadresse aus User-Secrets
- **GIVEN** ein frischer Checkout, in dem `Parameters:openfoodfacts-contact-email` per `dotnet user-secrets` für den AppHost gesetzt ist
- **WHEN** der AppHost mit `dotnet run --project src/Gainer.AppHost` startet
- **THEN** startet die API mit dieser Adresse als `OpenFoodFacts__ContactEmail`.

#### Scenario: Wiederholter Start
- **GIVEN** der AppHost lief bereits und das Volume `gainer-postgres-data` besteht
- **WHEN** der AppHost erneut startet
- **THEN** gilt das gespeicherte Datenbankpasswort weiter und die API startet.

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

### Requirement: Readiness prüft Grenzen der KI-Kontingente

`/health/ready` SHALL „nicht bereit“ melden, wenn für den Screenshot-Import (`TrainingImport`) oder den Muskelvorschlag (`MuscleSuggestion`) die Tagesgrenze je Nutzer nicht zwischen 1 und 1.000 oder die Zahl gleichzeitiger Anfragen nicht zwischen 1 und 32 liegt oder ein Wert nicht lesbar ist. Bei einem Wert außerhalb der Grenzen MUST die Meldung des Checks den Abschnitt nennen und MUST NOT den konfigurierten Wert enthalten. Ohne Konfiguration gelten die Vorgabewerte.

#### Scenario: Ungültiger Wert
- **GIVEN** `TrainingImport:DailyRequestsPerUser` steht auf 0
- **WHEN** der Deploy `/health/ready` abfragt
- **THEN** ist die Instanz nicht bereit, und die Meldung des Checks nennt `TrainingImport`

#### Scenario: Vorgabewerte
- **GIVEN** die Abschnitte `TrainingImport` und `MuscleSuggestion` fehlen in der Konfiguration
- **WHEN** der Deploy `/health/ready` abfragt
- **THEN** meldet der Check für die KI-Kontingente „bereit“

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

### Requirement: Release liefert Backend und App vom selben Commit
Der Workflow `Release` SHALL nur per manuellem Dispatch von `main` laufen. Er SHALL zuerst Version, SHA und Notes prüfen, dann das Backend mit genau dieser SHA in Production deployen, danach für dieselbe SHA die Flutter-Prüfungen und den iOS-Simulator-Lauf ausführen und erst dann die App mit `CFBundleShortVersionString = X.Y.Z` zu TestFlight hochladen. Schlägt eine Prüfung fehl, SHALL kein nachfolgender Job laufen.

#### Scenario: Gültiges Release
- **GIVEN** ein Draft-Release `v0.2.0` mit passenden Notes und eine SHA auf `main`
- **WHEN** `Release` mit `version=v0.2.0` und dieser SHA von `main` gestartet wird
- **THEN** wird zuerst das Backend mit der SHA deployt, danach laufen die Gate-Jobs für dieselbe SHA, und die App wird mit Version `0.2.0` zu TestFlight hochgeladen

#### Scenario: Dispatch von einem anderen Branch
- **GIVEN** `Release` wird von einem Feature-Branch gestartet
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` fehl, und weder Deploy noch Upload noch Veröffentlichung laufen

#### Scenario: Ungültige Version oder SHA
- **GIVEN** die Version ist kein `vMAJOR.MINOR.PATCH`, als Tag bereits vergeben, nicht größer als der höchste `v*`-Tag (ohne Tag: nicht größer als `0.1.0`), oder die SHA ist keine 40-stellige SHA auf `main`
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` mit einer Fehlermeldung fehl, und kein weiterer Job läuft

### Requirement: Release startet nur mit vorbereiteten Notes
`validate` SHALL fehlschlagen, wenn es nicht genau ein Draft-Release mit `tag_name` gleich der Version gibt, dessen Body nach Trim als erste Zeile exakt `<!-- gainer-release-notes: vX.Y.Z sha=<sha> -->` mit derselben Version und SHA trägt und danach mindestens eine Inhaltszeile hat. Die Meldung SHALL auf den Skill `release` verweisen. API-Fehler SHALL als Fehlschlag gelten.

#### Scenario: Notes fehlen oder passen nicht
- **GIVEN** zur Version gibt es keinen Draft, der Body ist leer, der Marker fehlt, nennt eine andere Version oder SHA, oder der Body enthält nur den Marker
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` mit Verweis auf den Skill `release` fehl, und es entstehen weder Deploy, Upload, Tag noch veröffentlichtes Release

#### Scenario: GitHub-API nicht erreichbar
- **GIVEN** die Abfrage der Releases schlägt fehl
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` fehl, statt ein fehlendes Release anzunehmen

### Requirement: Tag und Veröffentlichung erst nach erfolgreicher Auslieferung
Erst wenn Deploy und TestFlight-Upload erfolgreich waren, SHALL `publish` den Tag `vX.Y.Z` auf die SHA anlegen, das Draft-Release veröffentlichen und beides per Rücklesen prüfen. Bei einem Fehler davor SHALL das Release Draft ohne Tag bleiben, und ein erneuter Dispatch mit denselben Werten SHALL möglich sein. Nur `validate` und `publish` SHALL `contents: write` erhalten.

#### Scenario: Upload schlägt fehl
- **GIVEN** das Backend wurde deployt, der TestFlight-Upload schlägt fehl
- **WHEN** der Lauf endet
- **THEN** existiert kein Tag `vX.Y.Z`, das Release ist weiter Draft, und ein erneuter Dispatch mit derselben Version und SHA besteht `validate`

#### Scenario: Erfolgreiches Release
- **GIVEN** Deploy und Upload waren erfolgreich
- **WHEN** `publish` läuft
- **THEN** zeigt Tag `vX.Y.Z` auf die SHA, und das Release ist veröffentlicht

### Requirement: Versionsquelle manueller TestFlight-Uploads
Die manuellen Dispatches von `Deploy production` und `Mobile CI` SHALL mit ihren bisherigen Inputs weiter funktionieren. Ein signierter Build SHALL die Marketing-Version aus dem Input `marketing_version` (Format `X.Y.Z`, sonst Fehler) nehmen, sonst aus dem höchsten `v*`-Tag ohne `v`, sonst aus `pubspec.yaml`. Ein manueller Lauf und ein Release-Lauf SHALL sich nicht gegenseitig abbrechen.

#### Scenario: Manueller Upload nach einem Release
- **GIVEN** der höchste Tag ist `v0.2.0` und `marketing_version` ist leer
- **WHEN** jemand `Mobile CI` mit `upload_testflight` von `main` startet
- **THEN** trägt die App die Version `0.2.0`

#### Scenario: Ungültige Marketing-Version
- **GIVEN** `marketing_version` ist `1.2`
- **WHEN** der signierte Build läuft
- **THEN** schlägt der Schritt vor dem Zugriff auf die Signierung mit einer Fehlermeldung fehl

### Requirement: Release bündelt App-Notes in den Build
`validate` SHALL aus dem Draft nur „Neu und verbessert“, „Fehlerbehebungen“ und „KI-Assistenten“ in dieser Reihenfolge ohne Marker, HTML-Kommentare und Inline-Auszeichnung als einzeiliges JSON `app_notes` samt `has_app_notes` liefern. `ios` SHALL es an `mobile.yml` geben; `signed-ipa` SHALL es nur bei nicht leerem Input als Asset schreiben und bei ungültigem JSON oder anderer Version abbrechen.

#### Scenario: Release mit Notes
- **GIVEN** ein Draft `v0.3.0` mit „Neu und verbessert“, „Fehlerbehebungen“, „KI-Assistenten“ und „Intern“
- **WHEN** `Release` läuft
- **THEN** enthält der Build `release_notes.json` mit Version `0.3.0` und nur den drei nutzersichtbaren Abschnitten, „KI-Assistenten“ nach „Fehlerbehebungen“, und der TestFlight-Text enthält dieselben Abschnitte

#### Scenario: Release nur mit KI-Assistenten
- **GIVEN** der Draft hat nur die Abschnitte „KI-Assistenten“ und „Intern“
- **WHEN** `validate` läuft
- **THEN** ist `has_app_notes` `true` und `sections` enthält nur „KI-Assistenten“

#### Scenario: Release nur mit Intern
- **GIVEN** der Draft hat nur den Abschnitt „Intern“
- **WHEN** `validate` läuft
- **THEN** ist `has_app_notes` `false`, `sections` ist leer, und die App zeigt kein Sheet

#### Scenario: Build ohne Release
- **GIVEN** ein manueller `mobile.yml`-Lauf oder ein PR-Build
- **WHEN** die App gebaut wird
- **THEN** bleibt die eingecheckte Datei `{}`

#### Scenario: Notes passen nicht zur Version
- **GIVEN** der Input `release_notes` ist kein gültiges JSON oder nennt eine andere Version als `APP_MARKETING_VERSION`
- **WHEN** `signed-ipa` läuft
- **THEN** schlägt der Job vor dem Build fehl

### Requirement: Release setzt What to Test in TestFlight
Hat das Release App-Notes, SHALL ein Job `testflight-notes` nach `ios` im Environment `ios-beta` den Klartext (höchstens 4000 Zeichen, gekürzt an ganzen Punkten) als „What to Test“ der primären Locale setzen, erst bei `VALID`, und zurücklesen. `publish` SHALL nicht von ihm abhängen. Schlüssel und Token SHALL in keiner Ausgabe erscheinen.

#### Scenario: Build wird verarbeitet
- **GIVEN** der Build ist zuerst `PROCESSING`, dann `VALID`
- **WHEN** `testflight-notes` läuft
- **THEN** wartet der Job, setzt den Text per PATCH der vorhandenen oder POST einer neuen Lokalisierung (bei 409 erneut lesen und PATCH) und prüft ihn durch Rücklesen

#### Scenario: Build ungültig oder Zeitüberschreitung
- **GIVEN** der Build wird `FAILED` oder `INVALID` oder ist nach 45 Minuten nicht `VALID`
- **WHEN** `testflight-notes` läuft
- **THEN** schlägt der Job fehl, Tag und Release werden trotzdem veröffentlicht, und das RUNBOOK beschreibt den Handweg

#### Scenario: Release ohne App-Notes
- **GIVEN** `has_app_notes` ist `false`
- **WHEN** der Release-Workflow läuft
- **THEN** wird `testflight-notes` übersprungen

### Requirement: Dependabot aktualisiert die OpenSpec-CLI regelmäßig
`.github/dependabot.yml` SHALL einen `npm`-Eintrag für `/tools/openspec` mit monatlichem Intervall enthalten. Minor- und Patch-Updates SHALL in einer Gruppe gebündelt sein; Major-Updates SHALL als eigener PR erscheinen und SHALL NOT per `ignore` ausgeschlossen sein. Ein Offline-Test SHALL das prüfen.

#### Scenario: Eintrag vorhanden
- **GIVEN** die aktuelle `.github/dependabot.yml`
- **WHEN** der Test läuft
- **THEN** findet er den `npm`-Eintrag für `/tools/openspec` mit `interval: monthly` und einer Gruppe mit `update-types: [minor, patch]` und besteht

#### Scenario: Major ausgeschlossen oder Eintrag fehlt
- **GIVEN** der Eintrag fehlt, hat ein anderes Intervall, bündelt auch `major` oder schließt Majors per `ignore` aus
- **WHEN** der Test läuft
- **THEN** schlägt er mit dem verletzten Punkt in der Meldung fehl

### Requirement: Manueller Deploy zeigt den Abgleich mit dem letzten Release
Ein direkt gestarteter `Deploy production`-Lauf SHALL nach der Revisionsprüfung in der Job-Zusammenfassung angeben, ob die deployte SHA dem Commit des letzten veröffentlichten Release entspricht. Bei Abweichung oder fehlgeschlagenem Abgleich SHALL er zusätzlich eine Warnung ausgeben. Der Hinweis SHALL den Deploy nie fehlschlagen lassen. Ein Aufruf aus dem Workflow `Release` SHALL keinen Hinweis schreiben.

#### Scenario: Deploy entspricht dem letzten Release
- **WHEN** `Deploy production` direkt mit der SHA gestartet wird, auf die der Tag des letzten veröffentlichten Release zeigt
- **THEN** nennt die Job-Zusammenfassung, dass der Deploy diesem Release entspricht, und es gibt keine Warnung

#### Scenario: Deploy weicht vom letzten Release ab
- **WHEN** `Deploy production` direkt mit einer anderen SHA gestartet wird
- **THEN** nennen Job-Zusammenfassung und Warnung den Tag des letzten Release und dessen kurze SHA, und der Deploy läuft weiter

#### Scenario: Noch kein veröffentlichtes Release
- **WHEN** die GitHub-API für das letzte Release 404 meldet
- **THEN** nennt die Job-Zusammenfassung, dass es noch kein veröffentlichtes Release gibt, und der Deploy läuft weiter

#### Scenario: Abgleich nicht möglich
- **WHEN** eine API-Anfrage fehlschlägt oder Repository oder SHA ungültig sind
- **THEN** nennen Job-Zusammenfassung und Warnung, dass der Abgleich nicht möglich war, und der Deploy läuft weiter

#### Scenario: Aufruf aus Release
- **WHEN** der Workflow `Release` `deploy.yml` aufruft
- **THEN** läuft der Hinweisschritt nicht

### Requirement: OpenSpec-Werkzeugkette nutzt tar ab 8.0.2
`tools/openspec` SHALL `tar` per npm-`overrides` auf `^8.0.2` festlegen, solange eine Abhängigkeit der OpenSpec-CLI eine verwundbare ältere Version verlangt. Ein Offline-Test SHALL prüfen, dass `tools/openspec/package-lock.json` `node_modules/tar`, falls vorhanden, auf eine Version ab 8.0.2 auflöst.

#### Scenario: Lock mit tar 8
- **GIVEN** `tools/openspec/package-lock.json` löst `node_modules/tar` auf 8.1.2 auf
- **WHEN** der Test läuft
- **THEN** besteht er

#### Scenario: Lock ohne tar
- **GIVEN** das Lock enthält kein `node_modules/tar`
- **WHEN** der Test läuft
- **THEN** besteht er

#### Scenario: Lock mit verwundbarem tar
- **GIVEN** das Lock löst `node_modules/tar` auf 7.5.24 auf
- **WHEN** der Test läuft
- **THEN** schlägt er mit der gefundenen Version in der Meldung fehl

### Requirement: Zeitgesteuerte TestFlight-Erneuerung

Der Workflow „TestFlight refresh“ SHALL wöchentlich (`23 5 * * 1`) das Alter des jüngsten Builds der App in App Store Connect (`uploadedDate`) prüfen und nur hochladen, wenn dieser Build mindestens 60 ganze Tage alt ist oder die App keinen Build hat. Die Schwelle MUST eine Konstante im Skript sein. Der Upload MUST über „Mobile CI“ vom aktuellen `main` laufen.

#### Scenario: Jüngster Build 59 Tage alt
- **GIVEN** der jüngste Build der App wurde vor 59 Tagen hochgeladen
- **WHEN** der wöchentliche Lauf startet
- **THEN** ist `due` false, es startet kein Build und nichts wird nach App Store Connect geschrieben

#### Scenario: Jüngster Build 60 Tage alt
- **GIVEN** der jüngste Build der App wurde vor 60 Tagen hochgeladen
- **WHEN** der wöchentliche Lauf startet
- **THEN** lädt der Workflow einen signierten Build vom aktuellen `main` hoch
- **AND** ein zweiter Lauf danach sieht einen Build mit Alter 0 und lädt nicht erneut hoch

### Requirement: Build-Nummer der TestFlight-Erneuerung

Die Ziel-Version MUST wie beim manuellen Upload der höchste `v*`-Tag sein, sonst die Version aus `pubspec.yaml`. Die Build-Nummer MUST um eins größer sein als der größte erste Teil aller Build-Nummern dieser Version, numerisch verglichen, und `1`, wenn es keinen gibt; über `9999` MUST der Lauf vor dem Upload fehlschlagen.

#### Scenario: Nächste Build-Nummer
- **GIVEN** die Ziel-Version hat die Builds `3.1` und `812.1`
- **WHEN** der Lauf die Build-Nummer bestimmt
- **THEN** ist sie `813`

#### Scenario: Build-Nummer ausgeschöpft
- **GIVEN** die Ziel-Version hat den Build `9999`
- **WHEN** der Lauf die Build-Nummer bestimmt
- **THEN** schlägt er mit einer klaren Meldung fehl, bevor ein Build startet

### Requirement: Verteilung der TestFlight-Erneuerung

Nach dem Upload MUST der Workflow die What-to-Test-Notiz „Automatischer Testbuild vom aktuellen Entwicklungsstand, damit TestFlight nicht abläuft.“ in der Hauptsprache setzen, den Build der Gruppe aus `TESTFLIGHT_EXTERNAL_GROUP` zuweisen und zur Beta-Prüfung einreichen; eine bestehende Einreichung gilt als Erfolg. Fehlt die Variable, MUST er ohne Zuweisung und Einreichung grün enden und das melden; eine interne oder nicht gefundene Gruppe MUST ihn vor dem Upload fehlschlagen lassen.

#### Scenario: Verteilung an die externe Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine externe Gruppe und der Upload ist erfolgt
- **WHEN** App Store Connect den Build als `VALID` meldet
- **THEN** setzt der Workflow What to Test, weist den Build der Gruppe zu und reicht ihn zur Beta-Prüfung ein
- **AND** antwortet App Store Connect bei der Einreichung mit 409 und besteht für den Build schon eine Einreichung, endet der Lauf grün mit Hinweis

#### Scenario: Gruppe nicht gesetzt
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` ist leer
- **WHEN** der Lauf nach dem Upload verteilt
- **THEN** setzt er What to Test, weist keiner Gruppe zu, reicht nicht ein und endet grün mit Hinweis in der Zusammenfassung

#### Scenario: Interne Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine Gruppe mit `isInternalGroup` true
- **WHEN** der Lauf entscheidet
- **THEN** schlägt er fehl, bevor ein Build startet

### Requirement: Trockenlauf der TestFlight-Erneuerung

Ein manueller Lauf mit `dry_run` (Standard `true`) MUST nur lesend auf App Store Connect zugreifen, keinen Build starten und Alter, Version, nächste Build-Nummer und Gruppe in die Zusammenfassung schreiben. Mit `dry_run=false` MUST er ohne Altersprüfung hochladen und verteilen.

#### Scenario: Trockenlauf
- **GIVEN** ein manueller Lauf mit `dry_run=true`
- **WHEN** der Workflow läuft
- **THEN** sendet er nur lesende Anfragen an App Store Connect, startet keinen Build und zeigt Alter, Version, nächste Build-Nummer und Gruppe in der Zusammenfassung

### Requirement: Externes TestFlight vorbereitet

`deploy/RUNBOOK.md` SHALL einen Abschnitt „Externes TestFlight / Beta App Review“ mit Prüfkonto, Demodaten, Test Information, Prüfungen vor der Einreichung, Gruppenverwaltung, Löschanfragen und kopierfertigen Texten auf Deutsch und Englisch enthalten. Die Review Notes MUST jeweils kürzer als 4000 Byte sein. Der Abschnitt MUST NOT Zugangsdaten, konkrete Mail-Adressen oder Namen enthalten.

#### Scenario: Prüfkonto ohne echte Daten
- **GIVEN** der Betreiber legt das Prüfkonto nach dem Runbook an
- **WHEN** er es für die Beta App Review vorbereitet
- **THEN** entsteht es per Einladung ohne Adminrechte, enthält nur ausgedachte Trainings, Mahlzeiten und Check-ins, hat weder Strava, MCP noch Apple Health verbunden und hat die KI-Zustimmung noch nicht erteilt

#### Scenario: Keine Zugangsdaten im Repository
- **GIVEN** der Abschnitt im Runbook
- **WHEN** jemand ihn liest
- **THEN** stehen Passwort, Mail-Adressen und Namen nur im Passwortmanager bzw. in App Store Connect, und die Datenschutz-URL steht als `https://<GAINER_SITE>/datenschutz` mit dem Hinweis, die tatsächliche Domain einzusetzen

#### Scenario: Platzhalter vor der Einreichung geprüft
- **GIVEN** die erste Einreichung zur Beta App Review steht an
- **WHEN** der Betreiber die Prüfungen des Abschnitts ausführt
- **THEN** antwortet `https://<GAINER_SITE>/datenschutz` mit HTTP-Status 200, und `grep -c 'nicht konfiguriert'` auf die Seite ergibt 0, auch für `GAINER_PRIVACY_TRANSFERS`
- **AND** Name samt Postanschrift und Kontakt-Mail des Verantwortlichen sind vollständig
- **AND** der Betreiber hat je Anbieter Vertragsgesellschaft, Region der Verarbeitung (z. B. die tatsächliche B2-Region) und Grundlage der Übermittlung geprüft sowie, ob und wie lange der Host-Webserver IP-Adressen protokolliert, und diese Angaben stehen in `GAINER_PRIVACY_TRANSFERS`

#### Scenario: Review Notes stimmen mit der App überein
- **GIVEN** die englischen Review Notes
- **WHEN** ein Prüfer die App nutzt
- **THEN** findet er die Einladungspflicht, das Demo-Konto, die deutsche Oberfläche, den einmaligen Zustimmungsdialog vor KI-Funktionen, den Widerruf unter Mehr → Datenschutz und den optionalen Apple-Health-Zugriff so vor, wie die Notes sie beschreiben

#### Scenario: Löschanfrage ohne Löschfunktion
- **GIVEN** ein Tester bittet per Mail um Löschung seines Kontos
- **WHEN** der Betreiber dem Runbook folgt
- **THEN** folgt er dem Abschnitt „Löschanfragen“ und nicht einem manuellen SQL-Verfahren

### Requirement: Release und manueller Upload erreichen die externe TestFlight-Gruppe

Nach erfolgreichem Upload MUST der Release-Job `testflight-external` den `VALID` gemeldeten Build der Gruppe aus `TESTFLIGHT_EXTERNAL_GROUP` zuweisen und zur Beta-Prüfung einreichen, nach `testflight-notes`, auch wenn dieser übersprungen wurde oder fehlschlug, und ohne What to Test zu schreiben. `publish` MUST NOT von ihm abhängen. Leere Variable: grün mit Hinweis; interne oder unbekannte Gruppe: Fehler; bestehende Einreichung: Erfolg.

#### Scenario: Release mit gesetzter Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine externe Gruppe und der Release hat App-Notes
- **WHEN** der Upload erfolgreich war und `testflight-notes` What to Test gesetzt hat
- **THEN** weist `testflight-external` den Build mit Release-Version und Build-Nummer der Gruppe zu und reicht ihn zur Beta-Prüfung ein
- **AND** What to Test wird dabei nicht geschrieben

#### Scenario: Release ohne App-Notes
- **GIVEN** beide Notes-Abschnitte des Releases sind leer, `testflight-notes` wird übersprungen
- **WHEN** der Upload erfolgreich war
- **THEN** läuft `testflight-external` trotzdem und weist den Build der Gruppe zu

#### Scenario: Variable leer
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` ist leer
- **WHEN** `testflight-external` nach einem Release oder manuellen Upload läuft
- **THEN** weist er keiner Gruppe zu, reicht nicht ein und endet grün mit Hinweis „not set“ in der Zusammenfassung

#### Scenario: Interne Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine Gruppe mit `isInternalGroup` true
- **WHEN** `testflight-external` nach einem Release läuft
- **THEN** schlägt der Job ohne Zuweisung und Einreichung fehl, der Lauf ist rot
- **AND** `publish` hat das Release trotzdem veröffentlicht

#### Scenario: Bestehende Einreichung
- **GIVEN** für den Build besteht schon eine Beta-Einreichung
- **WHEN** App Store Connect die Einreichung mit 409 beantwortet
- **THEN** endet der Job grün mit Hinweis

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

### Requirement: Release nach vorübergehendem Runner-Fehler fortsetzen
Skill `release` und `deploy/RUNBOOK.md` SHALL bei einem Fehler vor `publish` drei Wege nennen: bei diagnostiziertem vorübergehendem Runner- oder Infrastrukturfehler `gh run rerun <run-id> --failed` im selben Run, ohne erneutes Backend-Deploy; nach auf `main` behobener Ursache in Workflow, Skripten oder Konfiguration einen erneuten Dispatch mit denselben Werten; bei Fehler im Code des Release-Commits einen neuen Ziel-Commit mit neuer Zustimmung.

#### Scenario: Simulator-Boot-Timeout nach erfolgreichem Deploy
- **GIVEN** `backend` war im Release-Run erfolgreich, `ios` scheitert am Simulator-Boot-Timeout des Runners
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** startet er `gh run rerun <run-id> --failed`, das Backend wird nicht erneut ausgerollt, und `ios` und die davon abhängigen Jobs bis `publish` laufen im selben Run erneut

#### Scenario: Behobener Workflow- oder Konfigurationsfehler
- **GIVEN** ein Release-Run scheiterte vor `publish` an einem Fehler in Workflow, Release-Skript oder Konfiguration, der danach auf `main` behoben wurde
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** dispatcht er `Release` erneut mit derselben Version und SHA, wie in „Tag und Veröffentlichung erst nach erfolgreicher Auslieferung“ erlaubt

#### Scenario: Fehler im Code des Release-Commits
- **GIVEN** ein Release-Run scheiterte vor `publish` an einem Fehler im App- oder Backend-Code des Ziel-Commits, der danach auf `main` behoben wurde
- **WHEN** der Agent dem Skill `release` oder dem Runbook folgt
- **THEN** führt er den Skill mit dem neuen Ziel-Commit ab der Ermittlung der Notes erneut aus und holt neue Zustimmung ein, statt mit der alten SHA zu dispatchen

### Requirement: Löschanfragen im Runbook

`deploy/RUNBOOK.md` SHALL einen Abschnitt „Löschanfragen“ enthalten: Anfrage prüfen (Absender gleich Konto-Mail), Konto deaktivieren, endgültig löschen und mit Textvorlage zu Frist, Backups (bis zu 12 Monate) und Geräten antworten. Die beantworteten Anfragen mit Datum MUST als Löschliste dienen, die nach jeder Wiederherstellung ab dem Snapshot-Zeitpunkt erneut ausgeführt wird. Er MUST die 90-Tage-Grenze der Geräte nennen.

#### Scenario: Löschung nach Wiederherstellung
- **GIVEN** der Betreiber stellt die Datenbank aus einem Snapshot wieder her
- **WHEN** er dem Runbook folgt
- **THEN** löscht er jedes Konto aus den beantworteten Anfragen seit dem Snapshot-Zeitpunkt erneut

#### Scenario: Grenzen genannt
- **WHEN** jemand den Abschnitt „Löschanfragen“ liest
- **THEN** steht dort, dass Geräte, die länger als 90 Tage offline waren oder auf denen inzwischen ein anderes Konto angemeldet ist, ihre lokale Kopie erst beim Entfernen der App verlieren, und dass `BACKUP_KEEP_MONTHLY` über 12 eine Anpassung der Datenschutzseite verlangt

### Requirement: Gesundheits-Einwilligung im Runbook

`deploy/RUNBOOK.md` MUST nennen, dass Konten mit „Löschung angefordert“ zeitnah über den Ablauf „Löschanfragen“ gelöscht werden, dass das Prüfkonto die Gesundheits-Einwilligung erteilt und die KI-Zustimmung aus bleibt, dass ältere App-Versionen nach dem Deploy `403 health_consent_required` erhalten, bis sie aktualisiert sind, und die Review Notes (DE/EN) die Löschung unter „Mehr → Datenschutz → Konto löschen“ nennen.

#### Scenario: Angeforderte Löschung
- **GIVEN** die Kontoverwaltung zeigt ein Konto mit „Löschung angefordert“
- **WHEN** der Betreiber dem Runbook folgt
- **THEN** löscht er das Konto über „Endgültig löschen …“ und führt es in der Löschliste

#### Scenario: Prüfkonto
- **WHEN** der Betreiber das Prüfkonto für die Beta App Review vorbereitet
- **THEN** erteilt er darin die Gesundheits-Einwilligung und lässt die KI-Zustimmung aus

#### Scenario: Review Notes nennen die Löschung
- **WHEN** der Betreiber die Review Notes aus dem Runbook kopiert
- **THEN** nennen sie auf Deutsch und Englisch die Löschanfrage unter „Mehr → Datenschutz → Konto löschen“, und jede Fassung bleibt unter 4000 Byte

### Requirement: Beta-Einreichung bei bereits eingereichtem Build

Antwortet App Store Connect auf die Beta-Einreichung mit HTTP 422 und einem Fehler-Code, der auf `INVALID_QC_STATE` endet, MUST das Skript wie bei 409 prüfen, ob für den Build eine Einreichung besteht; besteht sie, gilt das als Erfolg. Ohne Einreichung und bei 422 mit anderem Code MUST es mit Status und Code fehlschlagen.

#### Scenario: 422 bei bestehender Einreichung
- **GIVEN** für den Build besteht schon eine Beta-Einreichung
- **WHEN** App Store Connect die Einreichung mit 422 `ENTITY_UNPROCESSABLE.INVALID_QC_STATE` beantwortet
- **THEN** endet der Lauf grün mit „already submitted“

#### Scenario: 422 ohne Einreichung
- **GIVEN** für den Build besteht keine Beta-Einreichung
- **WHEN** App Store Connect die Einreichung mit 422 `ENTITY_UNPROCESSABLE.INVALID_QC_STATE` beantwortet
- **THEN** schlägt der Lauf fehl und die Meldung nennt 422 und `INVALID_QC_STATE`

#### Scenario: 422 mit anderem Code
- **GIVEN** App Store Connect beantwortet die Einreichung mit 422 und einem Code, der nicht auf `INVALID_QC_STATE` endet
- **WHEN** das Skript die Antwort auswertet
- **THEN** schlägt der Lauf ohne Prüfung einer bestehenden Einreichung fehl und nennt Status und Code

### Requirement: Alte Release-Images nach dem Deploy entfernen
Nach erfolgreichem Health-Check und Umschalten von `current` SHALL `deploy-release.sh` alle Tags der Repositories `<namespace>/gainer-*` mit `docker image rm` ohne `-f` entfernen, die weder zum aktuellen noch zum vorherigen Release gehören. Es SHALL keine Volumes, keine fremden Repositories und kein globales Prune anfassen. Ein Fehler beim Entfernen SHALL nur eine Warnung ins Log schreiben; der Deploy bleibt erfolgreich. Im Rollback SHALL nichts entfernt werden.

#### Scenario: Erfolgreicher Deploy entfernt alte Tags
- **GIVEN** lokal liegen die Gainer-Tags des aktuellen, des vorherigen und eines älteren Release sowie ein Tag eines fremden Repositorys
- **WHEN** `deploy-release.sh` erfolgreich endet
- **THEN** entfernt es nur die Tags des älteren Release aller Gainer-Repositories und behält aktuelle, vorherige und fremde Tags.

#### Scenario: Entfernen scheitert
- **GIVEN** `docker image rm` scheitert für einen alten Tag
- **WHEN** `deploy-release.sh` nach erfolgreichem Health-Check aufräumt
- **THEN** steht eine `WARNING`-Zeile mit dem Tag im Log, und das Skript endet mit Exit 0.

#### Scenario: Gescheiterter Deploy räumt nicht auf
- **GIVEN** der Health-Check des neuen Release scheitert
- **WHEN** `deploy-release.sh` die vorherige Version wieder startet
- **THEN** wird kein Image entfernt.

### Requirement: Begrenzte Container-Logs
Jeder Service in `deploy/compose.yaml` SHALL den Log-Treiber `json-file` mit `max-size` 10m und `max-file` 5 verwenden, also höchstens 50 MB Logs je Container. Logs SHALL NOT abgeschaltet werden; `docker compose logs` bleibt nutzbar. Die CI-Topologieprüfung SHALL fehlschlagen, wenn ein Service im gerenderten Compose-Modell keine solche Rotation hat.

#### Scenario: Alle Services rotieren ihre Logs
- **GIVEN** das gerenderte Compose-Modell mit Profil `operations`
- **WHEN** die Topologieprüfung läuft
- **THEN** hat jeder Service Treiber `json-file`, `max-size` 10m und `max-file` 5, und die Prüfung ist grün

#### Scenario: Neuer Service ohne Rotation
- **GIVEN** ein Service in `deploy/compose.yaml` ohne `logging`
- **WHEN** die Topologieprüfung läuft
- **THEN** schlägt sie fehl und nennt den Service

### Requirement: Edge leitet Teilen-Seiten ohne Zugriffsprotokoll weiter

Der Edge-Caddy SHALL `/s/*` mit denselben weitergeleiteten Headern wie `/api/v1/*` an die API leiten und MUST für diese Route `log_skip` setzen, damit kein Zugriffsprotokoll Tokens enthält. Das RUNBOOK MUST nennen, dass ein protokollierender Host-Caddy für `/s/*` ebenfalls `log_skip` braucht. `caddy validate` mit dem Image aus `deploy/Dockerfile.edge` MUST grün sein.

#### Scenario: Konfiguration gültig
- **WHEN** `docker run --rm --network none -v "$PWD/deploy/Caddyfile:/etc/caddy/Caddyfile:ro" caddy:2.11.9-alpine caddy validate --config /etc/caddy/Caddyfile` läuft
- **THEN** meldet Caddy „Valid configuration“ und `caddy adapt` zeigt für die Route `/s/*` `"log_skip": true`

### Requirement: Git-Hooks validieren geänderte Hauptspecs

`pre-commit` und `pre-push` SHALL bei mindestens einer geänderten Datei unter `openspec/specs/` zusätzlich zur Formatprüfung `openspec validate --specs --strict` mit der gepinnten CLI aus `tools/openspec/` ausführen und bei Fehlschlag oder fehlender CLI mit Exit 1 abbrechen. Ohne solche Datei SHALL der Hook die CLI nicht aufrufen. Scheitern Format- und OpenSpec-Prüfung, SHALL der Hook beide melden.

#### Scenario: Zu lange Anforderung
- **GIVEN** eine gestagte Hauptspec mit einer Anforderung über 500 Zeichen
- **WHEN** `git commit` den `pre-commit`-Hook ausführt
- **THEN** endet der Hook mit Exit 1, zeigt die Meldung der Validierung, und es entsteht kein Commit

#### Scenario: Nur Code oder aktiver Change
- **GIVEN** geänderte Dateien nur außerhalb von `openspec/specs/`, etwa `openspec/changes/<name>/tasks.md`
- **WHEN** der Hook läuft
- **THEN** ruft er die OpenSpec-CLI nicht auf

#### Scenario: CLI fehlt
- **GIVEN** eine geänderte Datei unter `openspec/specs/` und keine CLI unter `tools/openspec/node_modules/.bin/`
- **WHEN** der Hook läuft
- **THEN** endet er mit Exit 1 und nennt `npm ci --ignore-scripts --prefix tools/openspec`

### Requirement: Repository-Richtlinie prüft nur Repository-Dateien
`scripts/Test-ReleaseSafety.ps1 -CheckRepositoryPolicy` SHALL verbotene Abhängigkeiten und nicht freigegebene Medien nur in Dateien suchen, die im Arbeitsverzeichnis vorhanden und von Git getrackt oder neu und nicht ignoriert sind. Kann Git diese Dateien nicht auflisten, SHALL die Prüfung mit Fehler enden. Die Prüfung der mit `-ArtifactPaths` genannten Pfade SHALL auch ignorierte Dateien erfassen.

#### Scenario: Ignorierte Datei beeinflusst die Prüfung nicht
- **GIVEN** ein von Git ignoriertes Verzeichnis mit einer JSON-Datei, die eine verbotene Abhängigkeit nennt, und einer Mediendatei
- **WHEN** die Prüfung mit `-CheckRepositoryPolicy` läuft und die Repository-Dateien keinen Verstoß enthalten
- **THEN** endet sie erfolgreich

#### Scenario: Neue ungetrackte Datei mit Verstoß
- **GIVEN** eine neue, nicht ignorierte Datei mit einer verbotenen Abhängigkeit oder eine neue, nicht ignorierte Mediendatei
- **WHEN** die Prüfung mit `-CheckRepositoryPolicy` läuft
- **THEN** endet sie mit Fehler und nennt die Datei

#### Scenario: Git kann die Dateien nicht auflisten
- **GIVEN** ein Verzeichnis ohne Git-Repository
- **WHEN** die Prüfung mit `-CheckRepositoryPolicy` läuft
- **THEN** endet sie mit Fehler statt mit „passed“

#### Scenario: Release-Artefakt in ignoriertem Verzeichnis
- **GIVEN** ein ignoriertes Verzeichnis `artifacts/` mit einer Datei, die ein mögliches Secret enthält
- **WHEN** die Prüfung mit `-ArtifactPaths artifacts` läuft
- **THEN** endet sie mit Fehler und nennt die Datei

### Requirement: Importierbares Log-Dashboard der API

`deploy/grafana/gainer-api.json` SHALL ein Grafana-Dashboard mit Loki-Datenquelle als Import-Input sein. Jede Abfrage MUST den Stream `service_name="gainer-api"` lesen, Requests nur nach Methode, Routenvorlage, Status und Dauer auswerten und `/health/live` sowie `/health/ready` ausschließen. Alle Panels MUST in 26 Rasterzeilen passen.

#### Scenario: Import

- **GIVEN** ein Grafana mit einer Loki-Datenquelle
- **WHEN** der Betreiber die Datei importiert
- **THEN** fragt Grafana die Loki-Datenquelle ab, und jedes Panel nutzt sie

#### Scenario: Keine Kontodaten

- **WHEN** jemand die Abfragen des Dashboards liest
- **THEN** gruppiert keine Abfrage nach Korrelations-ID, Trace-ID oder Konto, und jede Request-Abfrage filtert die beiden Health-Routen heraus

#### Scenario: Warnungs-Panel ohne Meldungstext

- **GIVEN** eine Warnung, deren Meldung eine Konto-ID oder einen Strava-Antwortausschnitt enthält
- **WHEN** das Panel „Letzte Warnungen und Fehler“ sie anzeigt
- **THEN** zeigt es nur Stufe, Kategorie und Event-ID, nicht die Meldung

### Requirement: Dashboard-Abfragen an die Quelle gebunden

Jede Abfrage in `deploy/grafana/gainer-api.json` und `deploy/grafana/gainer-usage.json`, die eine bestimmte Zeile der API auswertet, MUST deren Stufe, Kategorie und Event-ID am Zeilenanfang verlangen.

#### Scenario: Gefälschte Zeile

- **GIVEN** eine Logzeile anderer Herkunft, deren Meldung den Text einer Request-Zeile, eines API-Starts oder einer Nutzungszeile samt Zeilenanfang nachahmt
- **WHEN** Grafana die Abfragen ausführt
- **THEN** ändert sie keines dieser Panels

### Requirement: SQL-Befehlslogs in Produktion ab Warning

`src/Gainer.Api/appsettings.Production.json` SHALL die Kategorie `Microsoft.EntityFrameworkCore.Database.Command` auf `Warning` setzen. Andere Kategorien und `appsettings.Development.json` SHALL unverändert bleiben.

#### Scenario: Produktion

- **GIVEN** die API läuft mit `ASPNETCORE_ENVIRONMENT=Production`
- **WHEN** sie eine SQL-Abfrage ausführt
- **THEN** schreibt EF Core dafür keine Logzeile auf `Information`

### Requirement: Einzeilige Konsolenlogs in Produktion

`src/Gainer.Api/appsettings.Production.json` SHALL den Konsolen-Formatter `simple` mit `SingleLine` setzen, damit jeder Logeintrag samt Meldung und Exception eine Zeile ist. Die Request-Zeile MUST weiter dem Muster des Dashboards entsprechen.

#### Scenario: Warnung in Loki

- **GIVEN** Alloy liest die Docker-Logs der API zeilenweise
- **WHEN** die API eine Warnung oder einen Fehler mit Exception loggt
- **THEN** enthält ein einziger Loki-Eintrag Stufe, Kategorie, Meldung und Exception

### Requirement: Log-Anbindung im Runbook

`deploy/RUNBOOK.md` SHALL einen Abschnitt „Log dashboard (Loki and Grafana)“ enthalten: Alloy liest nur die Logs des Compose-Service `api` mit Label `service_name="gainer-api"`, der Upload geht über ein privates Netz an einen Proxy, der nur `POST /loki/api/v1/push` mit Basic Auth annimmt, dazu Leseweg, Import und Kiosk-Playlist. Der Abschnitt MUST NOT Hostnamen, IP-Adressen oder Zugangsdaten des Betreibers nennen (Loopback erlaubt).

#### Scenario: Anbindung prüfen

- **WHEN** der Betreiber dem Abschnitt folgt
- **THEN** erhält er ohne Zugangsdaten `401` vom Proxy, mit Zugangsdaten `204`, und sieht danach `{service_name="gainer-api"}` in Grafana Explore

### Requirement: Aufbewahrung in Loki im Runbook

Der Runbook-Abschnitt „Log dashboard (Loki and Grafana)“ SHALL die vollständige Retention-Konfiguration für 7 Tage nennen (`retention_period: 168h`, Compactor mit Retention und `delete_request_store`, Schema `tsdb` `v13` mit 24h-Index) und dass Einträge nach spätestens 8 Tagen gelöscht sind, solange Loki läuft; Loki und Grafana laufen auf Geräten des Betreibers. Die Textvorlage für Löschanfragen MUST nennen, dass Betriebsprotokolle die Kontokennung bis dahin enthalten können.

#### Scenario: Frist passt zur Datenschutzseite

- **WHEN** der Betreiber Loki nach dem Runbook einrichtet
- **THEN** stimmt die dort genannte Löschfrist mit „nach spätestens 8 Tagen“ auf `/datenschutz` überein

### Requirement: Nutzungssummen im Betriebsprotokoll

Die API SHALL alle 15 Minuten eine Logzeile mit der Anzahl freigeschalteter Konten, neuer Konten in 30 Tagen und aktiver Konten in 24 Stunden, 7 und 30 Tagen schreiben, dazu App und KI-Assistent getrennt, sowie je genutztem MCP-Tool, Sync-Operation und Strava-Export eine Zeile mit Ergebnis und Anzahl. Die Zeilen MUST NOT Konto-ID, E-Mail, Gerätename oder eingetragene Werte enthalten. Offene Zähler MUST sie beim Beenden schreiben.

#### Scenario: Ein Konto mit mehreren Sitzungen

- **GIVEN** ein freigeschaltetes Konto hat in den letzten 24 Stunden zwei App-Sitzungen genutzt, ein gesperrtes Konto eine
- **WHEN** die API die Summen schreibt
- **THEN** zählt „active_24h“ genau 1

#### Scenario: Zähler beginnen neu

- **GIVEN** `get_overview` wurde seit der letzten Zeile dreimal aufgerufen
- **WHEN** die API zweimal nacheinander Summen schreibt
- **THEN** nennt die erste Ausgabe die Anzahl 3, die zweite enthält keine Zeile für `get_overview`

#### Scenario: Datenbank nicht erreichbar

- **WHEN** die Abfrage der Konten scheitert
- **THEN** schreibt die API eine Warnung und die Zähler, und der nächste Durchlauf versucht es erneut

### Requirement: Feste Namen in Nutzungszählern

Nutzungszähler MUST nur Namen registrierter MCP-Tools und bekannter Sync-Operationen enthalten. Ein anderer vom Client gesendeter Name MUST als `unknown` zählen. Eine wiederholt gesendete, schon gespeicherte Mutation SHALL NOT erneut zählen.

#### Scenario: Unbekannte Operation

- **WHEN** ein Client eine Mutation mit einer unbekannten Operation sendet
- **THEN** zählt die API sie als `sync unknown invalid`, und der gesendete Text steht nicht im Log

### Requirement: Dashboard Gainer Nutzung

`deploy/grafana/gainer-usage.json` SHALL ein Grafana-Dashboard mit Loki-Datenquelle als Import-Input sein, das aktive Nutzer, Konten, gespeicherte Aktionen der App, Werkzeuge der KI-Assistenten, KI-Aufrufe mit Tokens und Strava-Exporte zeigt. Jede Abfrage MUST den Stream `service_name="gainer-api"` lesen und MUST NOT nach Korrelations-ID, Trace-ID oder Konto gruppieren. Alle Panels MUST in 26 Rasterzeilen passen.

#### Scenario: Import

- **GIVEN** ein Grafana mit einer Loki-Datenquelle und Logs der API
- **WHEN** der Betreiber die Datei importiert
- **THEN** zeigen die Kacheln die zuletzt geschriebenen Summen, und keine Abfrage meldet einen Fehler

### Requirement: Fehlerübersicht im API-Dashboard

`deploy/grafana/gainer-api.json` SHALL zusätzlich die Quote der 5xx-Antworten, den letzten API-Start, die Endpunkte mit den meisten Antworten ab Status 400 ohne 401 und die Zahl der Warnungen und Fehler je Kategorie zeigen, ohne Meldungstext.

#### Scenario: Keine 5xx-Antwort

- **GIVEN** Requests im Zeitraum, keiner davon mit Status 5xx
- **WHEN** das Dashboard geladen wird
- **THEN** zeigt die Fehlerquote 0 %

### Requirement: Aufgerufene Workflows erhalten ihre Secrets

Ruft `Release` oder `TestFlight refresh` einen anderen Workflow des Repositorys auf, MUST der Aufruf jedes Secret, das der aufgerufene Workflow liest, namentlich weitergeben, auch wenn es nur im Environment `production` oder `ios-beta` liegt. `secrets: inherit` MUST NOT verwendet werden. Der Deploy-Workflow MUST seine VPS-Secrets als Pflicht deklarieren, damit die statische Prüfung einen Aufruf ohne sie ablehnt.

#### Scenario: Release-Deploy bekommt die VPS-Secrets
- **GIVEN** die VPS-Secrets liegen nur im Environment `production`
- **WHEN** `Release` den Deploy-Workflow aufruft
- **THEN** der Rollout-Job erhält `VPS_HOST`, `VPS_USER`, `VPS_SSH_KEY` und `VPS_KNOWN_HOSTS` mit ihren Werten

#### Scenario: Aufruf ohne Pflicht-Secret wird statisch abgelehnt
- **GIVEN** ein Aufruf des Deploy-Workflows gibt ein VPS-Secret nicht weiter
- **WHEN** `scripts/lint.sh` läuft
- **THEN** actionlint meldet das fehlende Pflicht-Secret und der Lint schlägt fehl

### Requirement: Release-Tag bei abweichenden Workflow-Dateien
Lehnt GitHub das Anlegen des Tags in `publish` mit 403 oder 404 ab, SHALL `release_guard.py` scheitern und als Ursache die Abweichung der SHA unter `.github/workflows/` vom Default-Branch nennen, samt Weg über einen Tag mit Betreiber-Token und erneutem Lauf nur von `publish`. `validate` SHALL bei dieser Abweichung warnen, ohne abzubrechen. Skill `release` und `deploy/RUNBOOK.md` SHALL den Weg nennen; der Skill legt den Tag nur für die zugestimmte Version und SHA an.

#### Scenario: Ziel-SHA weicht unter .github/workflows/ von main ab
- **GIVEN** die Ziel-SHA unterscheidet sich unter `.github/workflows/` von `main`, Deploy und Upload waren erfolgreich
- **WHEN** `validate` und danach `publish` laufen
- **THEN** warnt `validate` und läuft weiter, `publish` scheitert mit der Meldung zu Ursache und Weg, ohne das Draft zu ändern
- **AND** nach dem Tag mit Betreiber-Token auf der zugestimmten SHA übernimmt der erneute Lauf von `publish` den Tag und veröffentlicht das Release

#### Scenario: Keine Abweichung
- **GIVEN** die Ziel-SHA hat unter `.github/workflows/` denselben Stand wie `main`
- **WHEN** `validate` und `publish` laufen
- **THEN** erscheint keine Warnung, und `publish` legt den Tag an und veröffentlicht wie bisher

#### Scenario: Anderer API-Fehler beim Anlegen des Tags
- **GIVEN** `POST git/refs` scheitert mit einem Serverfehler wie 502
- **WHEN** `publish` läuft
- **THEN** scheitert der Guard mit der allgemeinen API-Meldung ohne den Hinweis auf Workflow-Dateien

#### Scenario: Tag zeigt auf eine andere SHA
- **GIVEN** der Tag `vX.Y.Z` existiert bereits und zeigt nicht auf die zugestimmte SHA
- **WHEN** der Agent dem Skill `release` folgt
- **THEN** hält er an, ohne den Tag zu ändern oder neu anzulegen
