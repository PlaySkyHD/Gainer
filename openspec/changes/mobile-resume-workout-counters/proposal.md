# Proposal

## Why

Bei #831 zählte der neue `WorkoutWatchEnergyRecorder` nach „Training fortsetzen“ die Uhrenergie doppelt. Weitere Fehler im selben Ablauf fanden erst spätere Review-Runden und Gitar: App-Neustart nach dem Fortsetzen, eingetragene Energie, verlorene Schätzung und ein Zwischenstand, den ein abgelehntes Fortsetzen überschrieb. Das kostete sechs zusätzliche Review-Runden und vier Archiv-Rücknahmen. Kein Regeltext nennt den Ablauf Beenden → „Training fortsetzen“; `.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, warnt nur vor verrutschten Vorwerten (#893).

## What Changes

- Neuer Regelpunkt als letzter Punkt in `.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“ (nach dem Vorwerte-Punkt aus #907): Zähler, Recorder und Entwürfe eines aktiven Trainings prüfen auch Beenden → „Training fortsetzen“, in derselben App-Sitzung und nach einem App-Neustart. Vier Unterpunkte nennen die überraschenden Eigenschaften:
  - `TrainingLogRepository.resumeWorkout` behält die `workoutId`;
  - `WatchSessionCoordinator` startet die Watch-App je Session-ID nur einmal je App-Sitzung;
  - `Workout.resolvedEnergy` verwirft die Schätzung eines aktiven Trainings;
  - Entwürfe in den Sync-Metadaten (etwa `workout-watch-metrics`) haben je Konto einen Schlüssel, daher vorher `_requireNoActiveWorkout(exceptId:)`.
- Spec `agent-workflows`: neue Anforderung „Fortsetzen eines Trainings in Mobile-Regeln prüfen“.

Non-Goals: kein App-Code (die Fehler aus #831 sind behoben); keine automatische Prüfung (kein mechanisch prüfbares Muster); nicht die allgemeine Review-Regel (#868) und nicht die Vorwerte-Regel (#907).

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; nur eine Agentenregel. Gehört zur Entwicklungsumgebung, nicht zur Produkt-Journey.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Fortsetzen eines Trainings in Mobile-Regeln prüfen“.

## Impact

`.agents/instructions/mobile.instructions.md` (Abschnitt „Aufbau“), `openspec/specs/agent-workflows/spec.md`.
