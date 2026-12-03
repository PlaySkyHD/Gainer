## Why

Ist das S3-Ziel des Backups falsch konfiguriert (etwa Bucket-ID statt Bucket-Name in `RESTIC_REPOSITORY`), hängt `deploy/scripts/backup.sh` minutenlang ohne Ausgabe (#538). Die Prüfung `restic snapshots >/dev/null 2>&1` verwirft die Meldungen von restic, und restic wiederholt Backend-Fehler wie „bucket does not exist“ mit Backoff. Jeder Fehler endet außerdem in `restic init`, das gegen einen fehlenden Bucket diesen Bucket anlegt.

## What Changes

- `backup.sh` prüft das Repository vor dem Datenbank-Dump mit `restic cat config --no-lock`, begrenzt auf 60 Sekunden und mit sichtbarer Ausgabe von restic. Ein Lock eines gleichzeitigen Laufs stört die Prüfung nicht; `restic backup` und `restic forget` warten weiter bis zu 10 Minuten darauf (#532).
- `restic init` läuft nur bei Exit-Code 10 („repository does not exist“). Jeder andere Fehler und die Zeitüberschreitung brechen mit Exit-Code ungleich 0 und einem Hinweis auf `RESTIC_REPOSITORY`, Bucket-Name und Schlüssel ab.
- Der Drill `scripts/Test-BackupRestoreDrill.sh` prüft einen nicht existierenden Bucket: Abbruch innerhalb einer Zeitgrenze, Exit ungleich 0, Meldung von restic in der Ausgabe, kein angelegter Bucket.
- `deploy/RUNBOOK.md` erhält einen Hinweis zur Fehlersuche.

Non-Goals: keine Alarmierung bei fehlgeschlagenen Backups, kein Backup vor Migrationen (#532). `restore.sh` bleibt unverändert: Es hat keine Existenzprüfung und verwirft keine Ausgabe von restic.

## Capabilities

### Modified Capabilities
- operations: neue Anforderung zur Repository-Prüfung vor dem Backup; der Restore-Drill prüft zusätzlich einen nicht existierenden Bucket; die Lock-Anforderung aus #532 gilt für `backup` und `forget`, die Prüfung liest ohne Lock.
