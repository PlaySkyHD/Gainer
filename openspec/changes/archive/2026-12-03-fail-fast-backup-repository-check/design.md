# Design

## Context

Das Backup-Image installiert restic aus dem Alpine-Paket; gemessen ist restic 0.18.1 (`deploy/Dockerfile.backup`, Basis `postgres:18.7-alpine3.24`). Messungen gegen den SeaweedFS-Emulator des Drills am 02.12.2026 (origin/main `d6abe12c`):

| Fall | Befehl | Ergebnis |
| --- | --- | --- |
| Bucket vorhanden, Pfad leer | `restic cat config` / `restic snapshots` | Exit 10 nach unter 1 s, „repository does not exist“ |
| Repository vorhanden | `restic cat config` | Exit 0 nach etwa 1 s |
| Bucket fehlt | altes `backup.sh` (`restic snapshots`) im Drill | wiederholt „Stat(<config/>) returned error, retrying after …: The specified bucket does not exist“ mit wachsendem Backoff; der Lauf hing 874 s |
| Falscher Zugriffsschlüssel | `restic cat config` | wiederholt „The access key ID you provided does not exist in our records“, Exit 1 nach 898 s |
| Host nicht auflösbar | `restic cat config` | wiederholt „dial tcp: lookup … no such host“, Exit 1 nach 901 s |
| Bucket fehlt, mit `timeout 20` | `restic cat config` | restic fängt SIGTERM ab, gibt „context canceled“ aus, Exit 1 nach 21 s |
| Bucket fehlt | `restic init` | Exit 0: restic legt den Bucket an |
| Fremder exklusiver Lock (laufendes `prune`) | `restic snapshots` / `restic cat config` | Exit 11 nach 1 s, „repository is already locked exclusively“ |
| Fremder exklusiver Lock | `restic cat config --no-lock` | Exit 0 nach 1 s |
| Bucket vorhanden, Pfad leer | `restic cat config --no-lock` | Exit 10 |

Exit 10 kommt also nur bei fehlendem Repository; Ziel- und Zugriffsfehler enden nach etwa 15 Minuten mit Exit 1. restic hat keine Option, die Gesamtdauer der Backend-Wiederholungen zu begrenzen; `--stuck-request-timeout` betrifft nur hängende Einzelanfragen und `-o s3.retries` nur den S3-Client darunter. Im Image ist `timeout` das BusyBox-Applet.

## Goals / Non-Goals

**Goals:**
- Falsches oder unerreichbares Ziel scheitert nach höchstens etwa einer Minute, mit der Meldung von restic im Journal.
- `restic init` nur, wenn restic eindeutig meldet, dass das Repository fehlt.
- Normale Backups gegen neue und bestehende Repositorys bleiben unverändert.

**Non-Goals:**
- Alarmierung, Backup vor Migrationen (#532), Änderungen an `restore.sh`.

## Decisions

- **`restic cat config` statt `restic snapshots`.** Beide liefern Exit 10 für ein fehlendes Repository, `cat config` liest aber nur eine Datei und braucht keinen Index.
- **Feste Zeitgrenze von 60 Sekunden über `timeout`.** Ein gesundes Ziel antwortet in wenigen Sekunden. Eine konfigurierbare Grenze bringt keinen Nutzen, und der Drill prüft so den Produktionswert. Verworfen: Wiederholungen von restic per Option begrenzen (gibt es nicht).
- **Exit-Code-Auswertung:** 0 weiter, 10 `restic init`, sonst Abbruch mit dem Exit-Code von restic. Ein Exit-Code 0 nach Zeitüberschreitung ist nicht möglich, weil restic dann mit 1 endet.
- **Prüfung ohne Lock.** #532 lässt Backups bis zu 10 Minuten auf den Lock eines gleichzeitigen Laufs warten. Mit Lock würde die Prüfung bei einem fremden Lock mit Exit 11 scheitern; eine Zeitgrenze von 60 Sekunden passt nicht zu 10 Minuten Warten. `--no-lock` liest nur die Konfiguration, daher stört ein Lock die Prüfung nicht. `restic backup` und `restic forget` warten weiter mit `--retry-lock 10m`.
- **Prüfung vor `pg_dump`.** Ein falsches Ziel bricht ab, bevor die Datenbank gelesen wird.
- **Keine Bucket-Anlage durch `restic init` bei fehlendem Bucket.** Ein fehlender Bucket liefert nicht Exit 10; dadurch legt das Skript keinen Bucket unter falschem Namen an.

## Risks / Trade-offs

- Ein langsames, aber korrektes Ziel, das länger als 60 Sekunden für `cat config` braucht, scheitert. Das gilt als Fehlkonfiguration und erscheint im Journal; der nächste Timer-Lauf versucht es erneut.
- Der Drill wird um etwa eine Minute länger.
