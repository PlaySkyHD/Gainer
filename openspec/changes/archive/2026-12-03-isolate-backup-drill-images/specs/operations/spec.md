## ADDED Requirements

### Requirement: Drill-Images je Lauf
`scripts/Test-BackupRestoreDrill.sh` SHALL Backup- und Migrator-Image unter Tags je Lauf bauen und nutzen und diese Tags beim Beenden entfernen, damit parallele Läufe aus mehreren Worktrees nicht das Image eines anderen Laufs prüfen.

#### Scenario: Parallele Läufe aus zwei Worktrees
- **GIVEN** zwei Worktrees mit unterschiedlichem `deploy/scripts/backup.sh` starten den Drill gleichzeitig auf demselben Docker-Host
- **WHEN** beide Läufe ihre Images bauen und die Backup-Container starten
- **THEN** prüft jeder Lauf das Image aus seinem eigenen Build, und nach dem Ende existieren die Tags des Laufs nicht mehr.
