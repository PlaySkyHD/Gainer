## Why

Bewegt sich `main` mit einer eigenen EF-Migration, während ein PR mit Migration offen ist, muss die eigene Migration neu erzeugt werden. Sonst liegt ihr Zeitstempel vor der neuen `main`-Migration und ihr Designer kennt deren Modell nicht. Bei #410 lief derselbe Handablauf dreimal (PRs #435, #436), ohne Skript und ohne Prüfung, dass `Up`/`Down` gleich bleiben (#453).

## What Changes

- Neues Skript `scripts/regenerate_migration.py --name <Name> [--base-ref origin/main]`: sichert und löscht die eigene Migration, stellt `AppDbContextModelSnapshot.cs` aus der Basis wieder her, führt `dotnet tool restore`, `dotnet restore`, `dotnet ef migrations add` und `dotnet format` aus und vergleicht die alte mit der neuen Migration ohne Zeitstempel. Gleicher Inhalt meldet `MIGRATION IDENTICAL`, sonst Diff und Exit 1.
- Python statt des im Issue vorgeschlagenen PowerShell-Skripts: Auf dem Agent-Host gibt es kein `pwsh`; die übrigen Agent-Helfer sind Python und laufen offline getestet in der CI.
- Schutz: Enthält die Basis bereits eine Migration dieses Namens, bricht das Skript vor jeder Änderung ab, statt eine leere Migration zu erzeugen.
- Lessons-Punkt „EF-Migrationen …“ nennt den Aufruf.

Non-Goals: automatisches Mergen von `main`, Datenbankzugriff, Änderungen an bestehenden Migrationen.

## Capabilities

### Modified Capabilities
- agent-workflows: Neu-Erzeugen einer EF-Migration nach bewegtem `main`.
