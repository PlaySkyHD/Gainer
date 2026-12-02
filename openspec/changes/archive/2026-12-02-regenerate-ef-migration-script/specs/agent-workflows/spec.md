## ADDED Requirements

### Requirement: EF-Migration nach bewegtem main neu erzeugen
Das Repository SHALL ein Skript `scripts/regenerate_migration.py` bereitstellen, das eine eigene EF-Migration gegen den Modell-Snapshot einer Basis (Standard `origin/main`) neu erzeugt und formatiert. Es SHALL die alte und die neue Migration ohne Zeitstempel vergleichen, bei gleichem Inhalt `MIGRATION IDENTICAL` ausgeben und sonst den Diff mit Exit 1 melden. Enthält die Basis bereits eine Migration dieses Namens, SHALL es vor jeder Änderung abbrechen.

#### Scenario: Main hat sich mit einer Migration bewegt
- **GIVEN** der Feature-Branch enthält `main` und eine eigene Migration mit älterem Zeitstempel
- **WHEN** der Agent `python3 scripts/regenerate_migration.py --name <Name>` ausführt
- **THEN** liegt die Migration mit neuem Zeitstempel und aktuellem Designer vor, und bei unverändertem `Up`/`Down` meldet das Skript `MIGRATION IDENTICAL`.

#### Scenario: Migration ist schon in der Basis
- **GIVEN** die Basis enthält bereits eine Migration mit diesem Namen
- **WHEN** das Skript startet
- **THEN** bricht es mit einer Meldung ab, ohne Dateien zu ändern.
