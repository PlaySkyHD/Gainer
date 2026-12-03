## Why

Bei #538 (PR #543) lief `scripts/Test-BackupRestoreDrill.sh` lokal parallel zum Drill eines anderen Worktrees (#532). Beide bauten die Images unter den festen Tags `gainer-backup:local` und `gainer-migrator:local`. Der zweite Build überschrieb das Image des ersten; der Backup-Container lief mit fremdem `backup.sh`, und der Drill scheiterte scheinbar am eigenen Fix. Das kostete einen Drill-Lauf von etwa 10 Minuten und eine Fehldiagnose (#544). Container und Netzwerk sind bereits je Lauf eindeutig (`gainer-backup-drill-$$`), die Images nicht.

## What Changes

- Der Drill baut und nutzt die Images unter Tags je Lauf (`gainer-backup:drill-$$`, `gainer-migrator:drill-$$`). Der Build setzt `GAINER_BACKUP_IMAGE` und `GAINER_MIGRATOR_IMAGE` auf diese Tags, statt sie mit `env -u` zu entfernen und die Compose-Defaults zu nutzen.
- `cleanup()` entfernt beide Tags; die Schichten bleiben im Build-Cache.
- Der Kopfkommentar nennt, dass parallele Läufe aus mehreren Worktrees sich nicht stören.

Die CI ist nicht betroffen: `backup-drill.yml` ruft nur das Skript auf, und der Job „Container images“ in `ci.yml` baut seine `:local`-Images selbst.

Non-Goals: Compose-Defaults in `deploy/compose.yaml`, andere Skripte oder Workflows ändern.

## Capabilities

### Modified Capabilities
- operations: Neue Anforderung „Drill-Images je Lauf“: der lokale Restore-Drill nutzt je Lauf eigene Image-Tags und entfernt sie danach.
