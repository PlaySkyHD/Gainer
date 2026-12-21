# Tasks

## 1. Regelpunkt

- [x] 1.1 `.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, direkt nach dem Punkt „Ändert ein Feature, was als Vorwert gilt …“: Regelpunkt aus #1139 einfügen, mit der Präzisierung, dass nur `bodyweightLoaded` ein Kg-Feld mit Platzhalter hat. Prüfung: `git grep -n 'isSetRecorded' -- .agents/instructions/mobile.instructions.md` trifft genau diese Zeile, und sie folgt direkt auf die Vorwert-Regel.
- [x] 1.2 Genannte Bezeichner gegen den Code prüfen. Prüfung: `git grep -n 'bool isSetRecorded' -- apps/mobile/lib/domain/models/training/workout_rules.dart` trifft, und `git grep -n 'kind != ExerciseKind.bodyweightOnly' -- apps/mobile/lib/ui/features/training/set_row.dart` belegt das fehlende Kg-Feld bei `bodyweightOnly`.

## 2. Abgleich

- [x] 2.1 `openspec validate mobile-set-completeness-per-kind --strict` grün und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün (der Review-Brief-Test liest `mobile.instructions.md`). Flutter-Läufe entfallen, weil sich kein Code ändert.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
