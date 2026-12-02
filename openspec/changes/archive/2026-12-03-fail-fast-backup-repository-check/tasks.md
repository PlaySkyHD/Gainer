## 1. Nachweis

- [x] 1.1 Verhalten von restic 0.18.1 im Backup-Image gegen den Emulator messen: leeres Ziel, bestehendes Repository, fehlender Bucket, falscher Schlüssel, nicht auflösbarer Host, `init` gegen fehlenden Bucket. Gesamtdauer der Wiederholungen festhalten (Ergebnis in design.md).
- [x] 1.2 Regressionstest im Drill: nicht existierender Bucket endet innerhalb einer Zeitgrenze mit Exit ungleich 0, Meldung von restic in der Ausgabe, Bucket nicht angelegt. Rot vor dem Fix belegt: altes Skript hing 874 s; mit Fix Exit 1 nach 63 s.

## 2. Umsetzung

- [x] 2.1 `deploy/scripts/backup.sh`: Prüfung mit `timeout 60 restic cat config` vor `pg_dump`, `restic init` nur bei Exit 10, sonst Abbruch mit Hinweis.
- [x] 2.2 `deploy/RUNBOOK.md`: Hinweis zur Fehlersuche (Bucket-Name statt Bucket-ID, Endpunkt, Schlüssel, Journal).

## 3. Validierung

- [x] 3.1 `shellcheck` für `backup.sh` und den Drill, `scripts/Test-BackupRestoreDrill.sh` vollständig grün (einschließlich Exit 64 für Nicht-`s3:`-Ziele, neues und bestehendes Repository), `openspec validate --strict`.
