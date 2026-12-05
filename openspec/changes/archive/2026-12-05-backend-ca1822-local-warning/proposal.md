# Proposal

## Why

In #634 / PR #653 machte `external_roslyn:CA1822` das Sonar-Gate rot, obwohl lokaler Build und Tests nichts meldeten (Issue #657). CA1822 ist in .NET 10 standardmäßig nur Suggestion; `.editorconfig` hebt nur CA1859, CA1861, CA1869 und drei MSTest-Regeln auf `warning`. Eine Messung auf main ergab mit CA1822 auf `warning` null Bestandsverstöße, die Regel lässt sich also ohne Bereinigung aktivieren.

## What Changes

- `.editorconfig`: `dotnet_diagnostic.CA1822.severity = warning` im Sonar-Block unter `[*.cs]`; im Migrationenabschnitt zusätzlich `dotnet_diagnostic.CA1822.severity = none` neben der CA1861-Ausnahme.
- `.agents/instructions/backend.instructions.md`: CA1822 in der Aufzählung der von Sonar importierten Roslyn-Regeln ergänzen.
- Non-Goals: keine Änderung an Sonar-Gate, SDK- oder NuGet-Pinning, keine weiteren Pfad-Ausnahmen, keine Refactorings ohne gemeldeten Verstoß.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „Von Sonar importierte CA-Regeln lokal melden“ umfasst CA1822; generierte Migrationen schalten CA1861 und CA1822 aus.

## Impact

- Betroffen: Build-Konfiguration aller C#-Projekte (einschließlich Testprojekten) über `.editorconfig` und `TreatWarningsAsErrors`; Agent-Instruction. Keine APIs, Datenmodelle, Sync- oder App-Verträge. Security: keine Auswirkung. Breaking Change nur für Entwickler: neuer Code mit zustandsfreien Instanzmethoden bricht den lokalen Build.
