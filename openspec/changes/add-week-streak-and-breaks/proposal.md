## Why

Das Wochenziel zeigt nur die laufende Woche; ob jemand seit Wochen dranbleibt, zeigt die App nicht (#1192). Ein Urlaub sieht aus wie eine Reihe verpasster Trainings.

## What Changes

- Die App zeigt ab zwei Wochen, wie viele Wochen in Folge das Wochenziel erreicht wurde: auf der Heute-Karte und in der Wochenrückschau.
- Neutrale Pause für einen Zeitraum, ohne Grund, in jedem Modus. Geplante und verpasste Trainings entfallen, die Trainingserinnerung schweigt, die Serie reißt nicht.
- Jede Woche wird an dem Ziel gemessen, das an ihrem Ende galt, auch in der Wochenrückschau.
- Pausen und frühere Ziele sind Teil des Rhythmus im Sync; der Rhythmus verlangt eine neue Protokollversion.
- MCP: `save_training_break`, `delete_training_break`, Pausen und Serie in den Lese-Tools, angepasste Skills und Anweisungen.
- Durch Verschieben frei gewordene Tage heißen „Rhythmus verschoben“ statt „Pausiert“.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-schedule`: Pause, Wochenserie, Ziel vergangener Wochen.
- `overview`: Pause in Plan-Karte, Monatskalender und „Heute wichtig“.
- `nutrition-targets`: Tagesart an Pausentagen.
- `week-review`: Serie und Ziel der Woche.
- `reminders`: keine Trainingserinnerung in der Pause.
- `ios-app`: Pause im Widget „Heute“.
- `offline-sync`: Pausen und frühere Wochenziele, Mindestprotokoll.
- `ai-connector`: Pausen schreiben, Serie lesen, kein Grund.

## Non-Goals

Wochenziel für Zyklus und feste Tage, Serie im Widget, Rekordserie, Grund einer Pause, Verlängern des Zyklus durch eine Pause, Mitteilungen zur Serie, Serie oder Pause auf geteilten Seiten.

## Impact

Zwei neue Tabellen im Schema `training`, Protokollsprung, App-Update nötig für den Rhythmus. `/datenschutz` und die Privacy Manifeste bleiben: ein Zeitraum ohne Grund ist Trainingsplanung, die „Training“ dort abdeckt.
