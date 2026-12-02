## Why

Sonar importiert die Roslyn-Regeln CA1859, CA1861 und CA1869 als neue Verletzungen von `playskyhd_gainer_backend`. Lokal haben sie nur den Standard-Schweregrad „suggestion“, deshalb bleibt `dotnet build Gainer.slnx` mit `TreatWarningsAsErrors` grün. PR #454 (CA1869) und PR #468 (CA1859, CA1861) brauchten deshalb je eine zusätzliche Fix- und CI-Runde von etwa 25 Minuten (#455).

## What Changes

- `.editorconfig` setzt unter `[*.cs]` CA1859, CA1861 und CA1869 auf `warning`. Mit `TreatWarningsAsErrors` aus `Directory.Build.props` bricht der lokale Build und die CI dann wie Sonar ab, auch in Testprojekten.
- EF-Migrationen unter `src/Gainer.Infrastructure/Persistence/Migrations/` sind generiert und in `sonar-backend.yml` von der Analyse ausgenommen. Für sie bleibt CA1861 aus; sonst bräche der Build an über 30 generierten `new[] { … }`-Spaltenlisten.
- Die Backend-Instructions nennen die Regeln im Abschnitt „Code“.

Non-Goals: weitere CA-Regeln ohne Sonar-Beleg, Änderungen an Sonar-Konfiguration oder bestehendem Code.

## Capabilities

### Modified Capabilities
- agent-workflows: Lokaler Build meldet die von Sonar importierten CA-Regeln.
