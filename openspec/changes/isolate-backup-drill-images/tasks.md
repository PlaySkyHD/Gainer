## 1. Drill-Skript
- [ ] 1.1 In `scripts/Test-BackupRestoreDrill.sh` die Image-Tags je Lauf vergeben, beim Build `GAINER_BACKUP_IMAGE`/`GAINER_MIGRATOR_IMAGE` setzen und die Tags in `cleanup()` entfernen.
- [ ] 1.2 Kopfkommentar um parallele Läufe ergänzen.

## 2. Validierung
- [ ] 2.1 `bash -n` und shellcheck auf das Skript; Drill lokal grün; nach dem Lauf sind die Tags des Laufs entfernt.
- [ ] 2.2 `openspec validate --strict` grün; Change im selben PR archivieren.
