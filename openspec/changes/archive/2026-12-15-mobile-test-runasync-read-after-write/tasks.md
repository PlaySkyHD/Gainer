# Tasks

## 1. Mobile-Instructions

- [x] 1.1 In `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, als letzten Unterpunkt unter dem Punkt zu `tester.runAsync(f)` (nach „Hängt ein Lauf ohne Ausgabe …“) festhalten, dass auch ein reines Lesen in `tester.runAsync` hinter der Drift-Sperre einer Schreiboperation aus der Fake-Zeit hängt, und die begrenzte Schleife mit dem Beispiel `_untilNoActiveWorkout` verlangen. Prüfung: `git grep -n '_untilNoActiveWorkout' -- .agents/instructions/mobile.instructions.md` zeigt genau einen Treffer direkt nach der Zeile mit `reporter expanded`; `git grep -n '_untilNoActiveWorkout' -- apps/mobile/test/ui/training/workout_watch_test.dart` belegt das Beispiel.
- [x] 1.2 Bestehende Szenarien bleiben erfüllt. Prüfung: `git grep -n '_runWithFrames' -- .agents/instructions/mobile.instructions.md` zeigt genau einen Treffer; `git grep -n -e 'eigene Instanz über denselben Store' -e 'reporter expanded' -- .agents/instructions/mobile.instructions.md` je einen Treffer direkt unter dem Punkt.

## 2. Abgleich

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate mobile-test-runasync-read-after-write --strict` und `scripts/lint.sh` grün; `git diff --stat $(git merge-base origin/main HEAD)` nennt außer dem Change nur `mobile.instructions.md`.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
