# Proposal

## Why

Der Test „offener Screen mit Fehlwerten: die Rückfrage bleibt stehen und beendet“ in `workout_watch_test.dart` war trotz #1034 in der CI erneut sporadisch rot (#1113, PR #1112). `_untilNoActiveWorkout` gibt nach 50 Runden stumm das noch aktive Training zurück, deshalb lässt sich nicht unterscheiden, ob der Tipp auf „Ohne Werte beenden“ ohne Wirkung blieb (H1) oder das Speichern unter Last zu langsam war (H2).

## What Changes

- `_untilNoActiveWorkout` scheitert nach der letzten Runde selbst, mit Rundenzahl, Sichtbarkeit der Rückfrage und `endedAtUtc` des gelesenen Trainings.
- Jede Warterunde bekommt zusätzlich 20 ms echte Wartezeit über `runAsync`; das Lesen bleibt über `_runWithFrames`, die Obergrenze bleibt 50 Runden.
- Vor dem Tipp prüft der Test die Taste mit `findsOneWidget`; für diesen Test ist `WidgetController.hitTestWarningShouldBeFatal` gesetzt und wird per `addTearDown` zurückgesetzt. Nach dem Tipp folgt ein `pump()`.

Non-Goals: kein Produktcode, keine größere Rundenzahl, kein `pumpAndSettle` mit Timeout. Keine Security-Auswirkungen, keine Breaking Changes. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Testinfrastruktur ohne Bezug zur Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Speichern nach dem Beenden im Watch-Test begrenzt abwarten“ um echte Wartezeit je Runde, Fehler mit Diagnose beim Abbruch und den geprüften Tipp ergänzen.

## Impact

`apps/mobile/test/ui/training/workout_watch_test.dart` und die Hauptspec `openspec/specs/agent-workflows/spec.md`.
