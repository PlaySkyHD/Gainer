## 1. Nachweis

- [ ] 1.1 Verhalten von restic 0.18.1 im Backup-Image gegen den Emulator messen: leeres Ziel, bestehendes Repository, fehlender Bucket, falscher Schlüssel, nicht auflösbarer Host, `init` gegen fehlenden Bucket. Gesamtdauer der Wiederholungen festhalten.
- [ ] 1.2 Regressionstest im Drill: nicht existierender Bucket endet innerhalb einer Zeitgrenze mit Exit ungleich 0, Meldung von restic in der Ausgabe, Bucket nicht angelegt. Rot vor dem Fix belegen.

## 2. Umsetzung

- [ ] 2.1 `deploy/scripts/backup.sh`: Prüfung mit `timeout 60 restic cat config` vor `pg_dump`, `restic init` nur bei Exit 10, sonst Abbruch mit Hinweis.
- [ ] 2.2 `deploy/RUNBOOK.md`: Hinweis zur Fehlersuche (Bucket-Name statt Bucket-ID, Endpunkt, Schlüssel, Journal).

## 3. Validierung

- [ ] 3.1 `shellcheck` für `backup.sh` und den Drill, `scripts/Test-BackupRestoreDrill.sh` vollständig grün (einschließlich Exit 64 für Nicht-`s3:`-Ziele, neues und bestehendes Repository), `openspec validate --strict`.
