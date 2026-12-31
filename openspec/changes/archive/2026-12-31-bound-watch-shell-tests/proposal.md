# Proposal: Tests der Shell-Gruppe im Watch-Test begrenzen

## Why

Ein Hänger in `apps/mobile/test/ui/training/workout_watch_test.dart` hat am 31.12.2026 einen CI-Shard bis zum Job-Limit blockiert, ohne den Test zu nennen (#1370). Der Tear-down wartet unbegrenzt auf das Schließen der Testdaten, und der Standard-Timeout von 10 Minuten griff nicht vor dem Job-Limit von 12 Minuten, das für den ganzen Shard gilt.

## What Changes

- Jeder Test der Gruppe „Beenden von der Uhr mit Shell“ scheitert spätestens nach 2 Minuten mit seinem Namen.
- Der Tear-down schließt die Testdaten begrenzt und mit Frames über `_runWithFrames`.
- Das direkte Lesen des aktiven Trainings in „geschlossener Screen mit Fehlwerten …“ läuft ebenfalls über `_runWithFrames`.
- Ein neuer Test deckt den nachgestellten Hänger ab: Schließen, während eine Transaktion aus der Fake-Zeit die Sperre von Drift hält.

**Non-Goals:** andere Testdateien, das Job-Limit, `UiDesignFixture`, ein allgemeiner Timeout für alle Widget-Tests. Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Tests der Shell-Gruppe im Watch-Test enden begrenzt“.

## Impact

- Nur `apps/mobile/test/ui/training/workout_watch_test.dart`. Kein Produktcode, keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit: keine Auswirkung.
- Einordnung: Testinfrastruktur, keine Produktfunktion.
