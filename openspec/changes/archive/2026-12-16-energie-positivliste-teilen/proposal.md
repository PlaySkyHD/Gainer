# Proposal

## Why

Ohne Körpergewicht blendet die Teilen-Seite geschätzte Energie aus, weil Schätzungen linear mit dem Gewicht wachsen und es verraten würden (#930). Heute entscheidet darüber die Liste der Schätzmethoden `UnitEnergyMethods.IsEstimate`. Kommt eine neue Schätzmethode zu `Known` hinzu, ohne dort aufgenommen zu werden, zeigt die Teilen-Seite ihre Energie und damit indirekt das Körpergewicht (#943). Die umgekehrte Liste ist sicherer: Nur gemessene oder eingetragene Methoden bleiben sichtbar.

## What Changes

- Neu `UnitEnergyMethods.IsMeasured` für `manual`, `watch` und `imported`.
- `SharedEnergy.IsHidden` blendet ohne Körpergewicht jede Energie aus, deren Methode nicht `IsMeasured` ist, auch eine unbekannte.
- Ein Unit-Test stellt sicher, dass jede Methode in `Known` genau eines von `IsMeasured` und `IsEstimate` ist.
- Für die heutigen sieben Methoden ändert sich nichts.

Non-Goals: „≈“-Anzeige und Schätzlogik (nutzen weiter `IsEstimate`), App-Enum `UnitEnergyMethod`, DB-Constraints, MCP-Tool-Beschreibungen.

Security: Härtung gegen das Verraten des Körpergewichts über künftige Methoden; keine neuen Daten oder Empfänger. Kein Breaking Change an API oder Datenmodell.

Phase: private Kernjourney (Teilen-Links).

## Capabilities

### New Capabilities

### Modified Capabilities
- `sharing`: „Geschätzte Energie nur mit Körpergewicht“ formuliert die Regel als Positivliste der gemessenen und eingetragenen Methoden; die Szenarien bleiben.

## Impact

- Backend: `UnitEnergyMethods` in `src/Gainer.Core/Training/UnitEnergy.cs`, `SharedEnergy.IsHidden` in `src/Gainer.Core/Sharing/ShareSnapshot.cs`. Aufrufer (`SharedEnergy.Visible`, `ShareWorkoutSnapshots`, `ShareCardioSnapshots`, `SharePeriods`) bleiben unverändert.
- Tests: `UnitEnergyFixtureTests`, neu `SharedEnergyTests` (Unit). Bestehende Teilen-Tests bleiben unverändert.
