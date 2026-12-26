# Proposal

## Why

Rund um die Trainingspause zeigen App und Assistent in Randfällen Ungenaues (#1212, gefunden im Review zu #1192): Menü und Kontext-Sheet bieten Verschiedenes, „Nächstes: …“ fehlt nach langen Pausen, `reschedule_workout` nennt den falschen Grund, manche Pausen lassen sich über MCP nicht kürzen, und zwei Specs nennen für den Rhythmus ein veraltetes Protokoll. Falsche Daten entstehen dabei nicht.

## What Changes

- Das Kontext-Sheet der Heute-Karte bietet in der Reihenfolge auch an einem Pausentag mit beendetem Training dieselben Aktionen wie das Menü „…“ und führt die gewählte Pausenaktion aus.
- Die Suche nach dem nächsten geplanten Training rechnet Pausentage nicht auf ihre 60 Tage an, in App und Server.
- `reschedule_workout` nennt beim Verschieben und Überspringen eines Trainings in der Pause die Pause als Grund.
- `save_training_break` kürzt eine vorhandene Pause auch dann, wenn sie vor mehr als 366 Tagen begann oder danach noch länger als 366 Tage ist.
- `ai-connector` und `offline-sync` nennen für den Rhythmus `SyncProtocol.TrainingBreaksVersion`.

Non-Goals: weitere veraltete Protokollzahlen (etwa 14 für beendete Trainings), das Szenario „App mit Protokoll 11“ zu Pausenvorgaben, neue Aktionen für Pausen, eine Protokollerhöhung. Keine Breaking Changes. Security: Der Nutzer kommt weiter nur aus der Sitzung, die Tools lesen und schreiben nur seinen Rhythmus. Zuordnung: private Kernjourney (Training).

## Capabilities

### New Capabilities

### Modified Capabilities
- `training-schedule`: neue Anforderung zum nächsten Training und zu den Aktionen bei Pause.
- `ai-connector`: neue Anforderung zum Kürzen und Erklären von Pausen; Protokollangabe des Rhythmus.
- `offline-sync`: Protokollangaben des Rhythmus, eine Anforderung umbenannt.

## Impact

- App: `training_schedule.dart`, `schedule_day_actions.dart`
- Server: `TrainingScheduleProjection`, `GainerScheduleTools`, `GainerScheduleWriteTools`, `GainerScheduleBreakTools`
- Vertrag: `contracts/fixtures/training-schedule.json`. HTTP-API, Datenmodell und Sync-Protokoll bleiben gleich.
