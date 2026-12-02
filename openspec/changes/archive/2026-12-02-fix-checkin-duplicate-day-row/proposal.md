## Why

Übernimmt `adoptLocalDay` einen lokalen, nie bestätigten Check-in nicht (etwa weil sein Outbox-Eintrag gerade gesendet wird), liegen für ein Datum zwei Zeilen lokal vor. `BodyRepository` zeigt dann beide im Verlauf und schreibt Änderungen an die zuerst gelesene, oft die abgelehnte lokale Zeile (#322, Rest aus #320/PR #321). Ernährung, Wasser und Aktivitätstage wenden die Regel „eine Zeile je Datum, bestätigte zuerst“ bereits an.

## What Changes

- `BodyRepository.read()` liefert je Datum genau einen Check-in, die bestätigte Zeile zuerst (`onePerLocalDate`).
- Alle Check-in-Schreiber (`saveCheckIn`, `updateSteps`, `updateBodyComposition`, `recordRestingMeasurement`, `flushPendingResting`, Health-Import) wählen die Tageszeile über `pickDayRow`, also die bestätigte.
- `TrainingLogRepository.readCheckIns()` (Kalender, Körpergewicht für Trainingsvolumen und Zusammenfassung) liefert ebenfalls je Datum einen Check-in, die bestätigte zuerst.
- `day_row_selection.dart` zieht von `nutrition/` nach `sync/` neben `day_adoption.dart`, weil Ernährung, Wasser, Aktivität und Körper die Auswahl teilen.

Non-Goals: keine Änderung an `adoptLocalDay`, am Sync-Protokoll oder am Server; die abgelehnte lokale Zeile wird nicht aufgeräumt. Ihre Werte fließen nicht in die bestätigte Zeile ein und bleiben nur im Sync-Konflikt sichtbar, wo der Nutzer sie verwerfen kann; das war schon vor dieser Änderung so.

## Capabilities

### Modified Capabilities
- body-tracking: ein Check-in je Datum beim Lesen und Schreiben in der App.
