## 1. Skript
- [x] 1.1 Offline-Tests für Dateisuche, Basisschutz, Vergleich ohne Zeitstempel und Ablauf mit simulierten Befehlen anlegen (zuerst rot).
- [x] 1.2 `scripts/regenerate_migration.py` umsetzen; Coverage-Konfiguration ergänzen.

## 2. Doku
- [x] 2.1 Lessons-Punkt „EF-Migrationen …“ um den Aufruf ergänzen.

## 3. Validierung
- [x] 3.1 Skript gegen eine vorhandene `main`-Migration ausführen: `MIGRATION IDENTICAL`, `git status` zeigt nur die umbenannten Migrationsdateien.
- [x] 3.2 Skill-Tests, `check_skill_layers.py` und `openspec validate --specs --strict` grün; Change im selben PR archivieren.
