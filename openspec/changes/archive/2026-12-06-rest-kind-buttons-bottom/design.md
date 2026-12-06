# Design

## Context

`workout_screen.dart` baut in `_pauseSlot` eine `GainerPillButton` „Pause starten · M:SS“, die `timer.start()` ruft (Bereit-Dauer der vorgewählten Art `nextKind`). Hervorhebung über `_restSuggested`. Die Schnellstarts je Art existieren nur im Timer-Sheet (`_RestKindQuickStarts`, `startRest(kind)`, Stapel-Schwelle 1,3). Anzeige-Vorlieben liegen in `TrainingPreferenceValues` (lokal, kontogebunden, ohne Sync) und werden über `WorkoutViewModel` und das Optionen-Sheet geschaltet.

## Goals / Non-Goals

**Goals:** beide Pausenarten unten mit einem Tipp starten; altes Verhalten per Schalter wiederherstellbar; genau eine Signalfläche.

**Non-Goals:** freie Shortcuts unten, Änderungen an Sheet, Pausenleiste, Autostart, Vorgaben oder Sync.

## Decisions

- **Startpfad:** Die vorgewählte Taste zeigt `remainingSeconds` und ruft `start()`, damit eine im Sheet angepasste Bereit-Dauer (±15 s) erhalten bleibt. Die andere Taste zeigt `presetSeconds(kind)` und ruft `startRest(kind)`, das die Art merkt, wie im Sheet. Alternative „beide über `startRest`“ verworfen: würde ±15 s verwerfen.
- **Hervorhebung:** nur die vorgewählte Taste kann `filled` werden; Signalbudget bleibt bei einer Fläche.
- **Reihenfolge:** Aufwärmen links, Normal rechts, wie im Sheet (Reihenfolge von `RestKind.values`).
- **Schalter-Ort:** Training-Optionen, Gruppe „Anzeige“, nach „RIR anzeigen“ (Nutzerentscheidung). Seite unter „Mehr“ verworfen: dort gibt es keine Trainings-Einstellungen.
- **Persistenz:** Feld `restKindButtons` in `TrainingPreferenceValues`, JSON-Schlüssel `restKindButtons`, nur `false` schaltet ab (fehlend = an). Keine Sync-Mutation, kein MCP: reine Bedienvorliebe.
- **Keys:** `workout-rest-start-warmup`/`-normal`, weil das Sheet `rest-timer-quick-start-<art>` schon verwendet und beide gleichzeitig im Baum stehen können.
- **Struktur:** die Tasten als eigenes privates Widget, damit `_pauseSlot` unter der Komplexitätsgrenze bleibt.

## Risks / Trade-offs

- Über der Zahlentastatur kosten zwei gestapelte Tasten bei großer Schrift mehr Höhe; akzeptiert, wie im Sheet. Bei 2,0 auf 320 pt bleiben die Eingaben des aktuellen Satzes im ersten Bild frei, „Notiz zum Satz“ erreicht man durch Scrollen; mit der Einzeltaste bleibt sie wie bisher sichtbar. Wer das nicht will, schaltet ab.
- Haben beide Arten dieselbe Dauer, bleiben die Beschriftungen verschieden.
