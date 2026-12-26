# Proposal

## Why

Aus dem Review zu #1202 (Übungen auf Zeit und Strecke) sind vier Randfälle offen (Issue #1203). Gespeichert wird nichts falsch, aber geteilte Seiten und die Übungsstatistik zeigen Irreführendes: „gleich“ gegenüber einem leeren Satz, einen Volumenvergleich mit 0 kg und einen leeren Graphen.

## What Changes

- Teilen-Seite, Spalte „Änderung“: Hat bei Sätzen ohne Strecke nur heute oder nur der Vorwert eine Dauer, steht dort „–“ statt „gleich“.
- Teilen-Seite, Volumenvergleich: Ohne Übung mit Wiederholungen entfallen Vergleich und „vorher 0 kg“, auch bei schon erstellten Links. Fehlen nur Übungen mit ausgeblendetem Körpergewicht, bleibt der Hinweis ohne Tabelle.
- Übungsstatistik: Die gewählte Kennzahl bleibt nur, solange eine gezeigte Einheit dafür einen Wert hat; sonst wählt die App eine mit Werten.
- MCP: Die Beschreibung von `get_workout` nennt Dauer und Strecke, die von `get_training_trends` die Ausnahme bei „repetitions per set“. Drei Kommentare in App und Watch nennen Dauer und Strecke.

Non-Goals: neue Kennzahlen, Volumen für Zeitsätze, Änderungen am Format der Momentaufnahme. Keine Breaking Changes: Tool-Namen, Parameter, Ergebnisse, HTTP-Verträge und Datenmodelle bleiben gleich. Keine Security-Auswirkungen; die Seite zeigt weniger, nicht mehr. Zuordnung: private Kernjourney (Training).

## Capabilities

### New Capabilities

### Modified Capabilities

- `sharing`: „Volumenvergleich mit dem letzten gleichen Training“ entfällt ohne Übung mit Wiederholungen; neue Anforderung „Änderung bei Zeit und Strecke“.
- `training-statistics`: neue Anforderung „Gewählte Kennzahl mit Werten“.

## Impact

`src/Gainer.Api/Sharing/SharePageWorkout.cs`, `src/Gainer.Api/Mcp/GainerMcpTools.cs`, `src/Gainer.Api/Mcp/GainerStatisticsTools.cs`, `apps/mobile/lib/ui/features/training/exercise_statistics_view_model.dart`; nur Kommentare in `GainerWatchScreen.swift`, `training_log_repository.dart` und `watch_platform.dart`. Tests: `SharePageTests`, `exercise_statistics_view_model_test.dart`.
