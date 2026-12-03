# Proposal

## Why

Wer nicht an festen Tagen trainiert, kann seine Pläne (etwa Ganzkörper A, B, C) heute nicht ohne Datum hintereinander abarbeiten: Zyklus und Feste Tage binden jedes Training an einen Tag und melden es als verpasst, wenn er ausfällt (Issue #546). Die frühere Rotation wurde mangels Nutzung entfernt; jetzt besteht der Bedarf.

## What Changes

- Dritter Rhythmus-Modus **Reihenfolge** (`sequence`): geordnete Liste von 1–28 eindeutigen Plänen ohne Datum und ohne Ruhetage.
- „Als Nächstes dran“ wird aus dem zuletzt beendeten Training eines Plans der Liste abgeleitet; „Überspringen“ und „Als Nächstes festlegen“ setzen einen synchronisierten Zeiger am Rhythmus (`nextPlanId`, `nextSetAt`).
- Optionales Wochenziel (1–7 Trainingstage, Mo–So) mit Fortschritt „Diese Woche: 2 von 3 Trainingstagen“.
- Im Modus Reihenfolge keine geplanten Termine, keine verpassten Trainings, kein Verschieben/Nachholen; Kalender zeigt nur Erledigtes, die Heute-Karte zeigt „Als Nächstes: <Plan>“.
- Sync-Protokoll 11: der Rhythmus braucht ab jetzt Protokoll 11. **BREAKING** für Apps mit Protokoll ≤ 10: sie erhalten den Rhythmus erst nach einem Update; Schreib-Tools für den Rhythmus verlangen ein Schreibgerät mit Protokoll 11.
- MCP: `save_training_schedule`, `get_training_schedule`, `get_training_today` kennen den Modus; `shift_training_schedule` und `reschedule_workout` lehnen ihn ab; der Skill `training-plan-builder` bietet ihn ohne feste Trainingstage an.

Zuordnung: private Kernjourney (Training planen und durchführen). Non-Goals: Wochenziel für Zyklus/Feste Tage, Erinnerungen, Cardio im Rhythmus, Wiederbelebung der alten Rotation (`SaveWorkoutRotation` bleibt abgelehnt).

Security: Plan-IDs der Liste und `nextPlanId` müssen dem angemeldeten Nutzer gehören; der Nutzer kommt weiterhin nur aus der Sitzung bzw. dem Connector-Token.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-schedule`: Modus Reihenfolge, „Als Nächstes dran“, Wochenziel, Heute-Karte und Tagesaktionen ohne Datum.
- `nutrition-targets`: automatische Tagesart im Modus Reihenfolge.
- `overview`: Kalender und Plan-Karte im Modus Reihenfolge.
- `offline-sync`: Protokoll 11 für den Rhythmus.
- `training-statistics`: Fixture-Parität für „als Nächstes“ und Wochenfortschritt.
- `ai-connector`: Rhythmus-Tools und Skill `training-plan-builder` mit Modus Reihenfolge; Schreiben des Rhythmus ab Protokoll 11.

## Impact

- Core: `TrainingSchedule`, `TrainingScheduleModes`, `TrainingScheduleValidation`, `TrainingScheduleMutations`, `TrainingScheduleProjection`.
- Persistenz: `AppDbContext.ConfigureTrainingSchedule`, neue Migration (Mode-Check, drei Spalten), `TrainingScheduleMutationHandler`, `TrainingScheduleQueries`.
- Sync/Contracts: `SyncResourceProtocol`, Sync-DTOs des Rhythmus, OpenAPI.
- MCP: `GainerScheduleTools`, `GainerScheduleWriteTools`, `TrainingWriteSupport`, Skill `training-plan-builder`.
- App: Modell, Codec, Merge, Projektion, Rhythmus-Editor, Heute-Karte, Tagesaktionen, Kalender, Sync-Protokollkonstante.
- Gemeinsame Fixture `contracts/fixtures/training-schedule.json`.
