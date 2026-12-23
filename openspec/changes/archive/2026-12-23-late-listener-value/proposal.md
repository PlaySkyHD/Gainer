# Proposal

## Why

Beginnt der Trainings-Tab mit einem laufenden Training und wird es beendet, zeigt der Abschnitt „Pläne“ weiter den alten Stand: Der eben trainierte Plan steht noch unter „HEUTE“ (#1162). Der Vergleichswert `_activeWorkoutId` ist ein `late`-Feld mit Initialisierer; Dart wertet es erst im Listener aus, also nach der Änderung, und das Neuladen entfällt. Dasselbe Muster trat in #1151 zweimal auf. Außerdem hingen in #1152 Widget-Tests an `await tester.runAsync(scheduler.dispose)`, und `flutter test --timeout 30s` brach sie nicht ab (#1165, hier enthalten); beides steht in keiner Regel.

## What Changes

- `TrainingPlansSection` setzt `_activeWorkoutId` in `initState`, bevor der Listener angemeldet wird.
- Ein Widget-Test beendet ein beim Aufbau laufendes Training und erwartet „Heute erledigt: Push A“.
- `mobile.instructions.md` bekommt in „Aufbau“ die Regel gegen `late`-Vergleichswerte mit Initialisierer und in „Prüfen“ zwei Unterpunkte: Hänger nach einem Echtzeit-Schritt in `runAsync` und Wirkung von `flutter test --timeout`.

Non-Goals: Änderungen an `ReminderScheduler` und seinen Tests, eine Lint-Regel für `late`, weitere `late`-Felder (alle durchgesehen, keines betroffen). Keine sichtbare Gestaltung ändert sich. Keine Breaking Changes. Security: nicht betroffen, nur lokale Daten des angemeldeten Kontos. Zuordnung: Journey Training (Rhythmus) und Agent-Tooling; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `training-schedule`: neue Anforderung „Rhythmus nach dem Ende eines laufenden Trainings“.
- `agent-workflows`: neue Anforderungen „Vergleichswert für Listener ohne late-Initialisierer“ und „Hängende Widget-Tests begrenzen“. „Begrenzte Schleife statt runAsync bei Arbeit in Fake-Zeit“ bleibt unverändert.

## Impact

- `apps/mobile/lib/ui/features/training/training_plans_section.dart`
- `apps/mobile/test/ui/training/training_plans_test.dart`
- `.agents/instructions/mobile.instructions.md`
- `openspec/specs/training-schedule/spec.md`, `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
