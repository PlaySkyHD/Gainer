# Tasks

## 1. Trainings-Tab

- [x] 1.1 Widget-Test in `apps/mobile/test/ui/training/training_plans_test.dart`: Rhythmus aus „Push A“ und „Pull B“, Training läuft beim Aufbau und wird beendet → „Heute erledigt: Push A“ (vor dem Fix rot).
- [x] 1.2 `_activeWorkoutId` in `initState` vor `addListener` zuweisen. Prüfung: Test aus 1.1 grün.

## 2. Regeln

- [x] 2.1 `late`-Regel in „Aufbau“ und zwei Unterpunkte in „Prüfen“ von `.agents/instructions/mobile.instructions.md`. Prüfung: Greps aus den Szenarien liefern je genau einen Treffer.
- [x] 2.2 Wirkung von `--timeout` belegen: ein nicht committetes `testWidgets`, das auf einen nie erfüllten `Completer` wartet, läuft mit `flutter test --timeout 10s` über das Limit hinaus; mit eigenem `timeout:` bricht es ab.

## 3. Prüfungen

- [x] 3.1 `flutter analyze`, `dart format`, Tests laut `scripts/affected_flutter_tests.py` und `openspec validate late-listener-value --strict` grün.
