# Tasks

## 1. Regelpunkt

- [x] 1.1 `.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, als letzter Punkt nach dem Vorwerte-Punkt (#907): Regelpunkt aus dem Refinement von #893 wörtlich einfügen, mit den vier Unterpunkten zu `TrainingLogRepository.resumeWorkout`, `WatchSessionCoordinator`, `Workout.resolvedEnergy` und `workout-watch-metrics` mit `_requireNoActiveWorkout(exceptId:)`. Prüfung: `git grep -n "resumeWorkout" -- .agents/instructions` trifft nur Zeilen dieses Punkts, `git grep -n 'WatchSessionCoordinator' -- .agents/instructions/mobile.instructions.md` genau einen Treffer im Abschnitt „Aufbau“.
- [x] 1.2 Genannte Bezeichner gegen den Code prüfen. Prüfung: `git grep -n "Future<Workout> resumeWorkout\|_requireNoActiveWorkout\|UnitEnergyValue resolvedEnergy\|'workout-watch-metrics'\|final Set<String> _started" -- apps/mobile/lib` trifft alle fünf.

## 2. Abgleich

- [x] 2.1 `openspec validate mobile-resume-workout-counters --strict` grün und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün (der Review-Brief-Test liest `mobile.instructions.md`). Flutter-Läufe entfallen, weil sich kein Code ändert.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
