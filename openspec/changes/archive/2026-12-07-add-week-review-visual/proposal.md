# Proposal

## Why

Nach dem Release der Wochenrückschau (#710) wirkt sie nicht wie der Rest der App: Die Karte „Deine Woche“ ist reiner Fließtext und wird leicht übersehen, das Sheet zeigt Kennzahlen nur als Beschriftung–Wert-Zeilen ohne Icons oder Visualisierung (#751, Sub-Issue #755). Seit `week-review-v2` (#754) liefert das Modell Tageswerte `days`, die einen Tagesstreifen Mo–So erlauben.

## What Changes

- Karte „Deine Woche“: statt des Satztexts bis zu vier Kennzahl-Kacheln im 2×2-Raster (Training, Volumen, Ernährung, Gewicht; Icon, Leitzahl, kurze Beschriftung, optional Skala) und darunter der Trainingsstreifen Mo–So. Ohne Kachel bleibt der bisherige Fallback-Text. Die Karte bleibt eine Taste, × bleibt eigene Taste; VoiceOver liest weiter die Sätze.
- Sheet „Wochenrückschau“: Satzblock entfällt sichtbar; oben ein Tagesstreifen (Training, Kalorien, Protein, Schritte, Cardio, nur Zeilen mit Daten) mit Tagesauswahl und Detailzeile, darunter Abschnitte mit Icon, Leitzahl und Skala zum Ziel sowie den bisherigen Nebenzeilen.
- Reine Stufen-/Zustandsfunktionen für den Streifen (Heatmap-Stufen 1–4 relativ zum Wochenmaximum, Zielstatus als Form).
- `GainerProgressBar` reicht `animateFromZero` an `GainerScale` durch; Skalen füllen sich beim ersten Aufbau einmal (450 ms), bei reduzierter Bewegung sofort; Wochenwechsel läuft per bestehender Feder.
- Große Schrift: ab Textskalierung > 1,5 Kacheln einspaltig und Streifenbeschriftungen über der Zeile.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `week-review`: Sätze nur noch für VoiceOver/MCP sichtbar; Sheet mit Tagesstreifen, Tagesauswahl und visuellen Abschnitten; Barrierefreiheit angepasst; neue Anforderung zur Darstellung der Tageswerte.
- `overview`: Karte „Deine Woche“ mit Kennzahl-Kacheln und Trainingsstreifen.

## Impact

- App: `apps/mobile/lib/ui/features/week_review/` (Karte, Sheet, neue Dateien für Kacheln, Streifen und Stufenfunktionen), `apps/mobile/lib/ui/core/components/gainer_progress_bar.dart`; Tests unter `apps/mobile/test/ui/week_review/`, Goldens.
- `ACCESSIBILITY.md`: Abschnitt „Rein visuelle Elemente“ um die Wochenrückschau ergänzt.
- Keine Änderung an Modell, Fixture, Server, MCP, Sync oder Datenbank. Keine neue Datenkategorie, kein neuer Empfänger.
- Journey: private Kernjourney (Rückblick auf die Woche).

## Non-Goals

- Datenmodell, Fixture, Server und MCP (#754); Zeile „Wochenrückschau“ im Statistik-Segment; Logik, wann die Karte erscheint; Inhalt der Sätze; Wasser im Streifen; Energiebilanz.
