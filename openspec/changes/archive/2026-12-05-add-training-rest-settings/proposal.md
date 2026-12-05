## Why

Aufwärmpausen sind kürzer als Pausen nach Arbeitssätzen. Der Pausentimer kennt heute nur eine zuletzt gestartete Dauer, die nur auf dem Gerät liegt und die ein AI-Coach weder lesen noch ändern kann (#654).

## What Changes

- Neue kontogebundene Sync-Ressource `TrainingRestSettings` mit zwei globalen Vorgaben: Aufwärmen (Standard 120 s) und Normal (Standard 180 s), je 5 bis 1800 Sekunden. Ohne gespeicherte Ressource gelten die Standardwerte, ohne dass Lesen etwas speichert.
- Mutation `saveTrainingRestSettings` ändert nur die genannten Felder auf einer Basisversion; Sync-Protokoll 12, ältere Apps erhalten `upgrade_required`.
- App: Repository über die bestehende Outbox, Drei-Wege-Merge je Feld, sichtbarer Konflikt bei verschiedenen Werten desselben Felds.
- MCP: `get_training_rest_settings` (lesend) und `set_training_rest_settings` (Schreibrecht, Bestätigung, Protokollschutz).
- Timer: Schnellstarts „Aufwärmen · M:SS“ und „Normal · M:SS“ in der großen Timeransicht, Editor „Pausenzeiten“ unter „Timer bearbeiten“, Vorauswahl nach erfasster Satzart. **BREAKING (Verhalten)**: Nach einer Pause steht die Vorgabe der aktuellen Pausenart bereit statt der zuletzt gestarteten Dauer; ±15 s und Shortcuts gelten nur für die eine Pause.
- Keine Protokollierung absolvierter Pausen, keine Vorgaben je Übung oder Plan, keine neue Automatik.

## Capabilities

### New Capabilities

### Modified Capabilities

- `rest-timer`: Pausenvorgaben, Schnellstarts, Editor, Pausenkontext; Schließen und Automatik nutzen die Vorgabe.
- `training-session`: Erfasster Satz wählt die Pausenart vor.
- `offline-sync`: Ressource `TrainingRestSettings`, Protokoll 12, Zusammenführen je Feld.
- `ai-connector`: Tools zum Lesen und Ändern der Pausenvorgaben, Schreiben nur mit Protokoll 12.

## Impact

- Backend: Core-Domäne, Migration `AddTrainingRestSettings`, Handler/Queries, Sync-Executor/-Processor, Protokollkonstanten, Connector-Writer, MCP-Tools, Skill- und Server-Anweisungen.
- App: Domänenmodell, Sync-Codec, Merge, Konfliktwiederherstellung, Protokoll 12, Repository, Timerzustand, Timer-Controller und -Sheets, Workout-ViewModel.
- Account-Export (über den Change Feed) und Kontolöschung (Cascade) schließen die Vorgaben ein.
