## ADDED Requirements

### Requirement: Fortsetzen eines Trainings in Mobile-Regeln prüfen
`.agents/instructions/mobile.instructions.md` SHALL als letzten Punkt im Abschnitt „Aufbau“ verlangen, dass Zähler, Recorder und Entwürfe eines aktiven Trainings auch Beenden → „Training fortsetzen“ prüfen, in derselben App-Sitzung und nach einem App-Neustart (#831). Der Punkt SHALL `TrainingLogRepository.resumeWorkout`, `WatchSessionCoordinator`, `Workout.resolvedEnergy` sowie `workout-watch-metrics` mit `_requireNoActiveWorkout(exceptId:)` nennen.

#### Scenario: Fortsetzen-Regel im Abschnitt Aufbau
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n 'WatchSessionCoordinator' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer im Abschnitt „Aufbau“, im Regelpunkt mit `resumeWorkout`, `Workout.resolvedEnergy` und `workout-watch-metrics`

#### Scenario: Zähler eines aktiven Trainings
- **GIVEN** ein Agent schreibt einen Zähler oder Recorder für ein aktives Training
- **WHEN** er nach der Mobile-Instruction Tests plant
- **THEN** decken die Tests Beenden → „Training fortsetzen“ in derselben App-Sitzung und nach einem App-Neustart ab
