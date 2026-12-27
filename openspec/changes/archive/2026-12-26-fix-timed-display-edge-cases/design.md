# Design

## Context

Siehe proposal.md. `TimedChange` rechnet `(45 - null) ?? 0` und liest einen fehlenden Wert als „kein Unterschied“. Eine Momentaufnahme mit Plan enthält immer einen Vergleich, auch ohne Zeilen. `_preselectMetric` behält eine Kennzahl, sobald sie zur Messart gehört; für Wiederholungen prüft das keine Werte.

## Goals / Non-Goals

- Ziel: Kein Vergleich und keine Kennzahl ohne Werte.
- Kein Ziel: neue Kennzahlen oder ein geändertes Format der Momentaufnahme.

## Decisions

- **Lösung im Renderer statt in der Momentaufnahme:** `ShareWorkoutSnapshots.Comparison` bleibt gleich, die Seite lässt leere Vergleiche weg. So stimmen auch schon erstellte Links. Verworfen: leere Vergleiche beim Erstellen weglassen; vorhandene Links zeigten den Fehler dann weiter. Überschrift und Befunde sind schon richtig, weil `ChangePercent` bei Vorher ≤ 0 keinen Wert liefert.
- **Reihenfolge der Änderung:** Gewicht, Strecke, Dauer. Bei gleicher Strecke und nur einer Dauer bleibt „gleich“, weil die Strecke verglichen ist.
- **Neue Vorauswahl nach der jüngsten Einheit:** zuerst die bisherige Vorauswahl der jüngsten Einheit, sonst die erste Kennzahl mit Werten derselben Messart, dann der anderen. Ohne Einheiten bleibt die Wahl wie bisher stehen.
- **UI, Persistenz, Sync, API:** Lokale Daten, Sync und API-Verträge ändern sich nicht. Die MCP-Beschreibungen sind reine Texte.

## Risks / Trade-offs

- [Nach dem Wiedereinschalten der Aufwärmsätze springt die Kennzahl nicht zur früheren Wahl zurück] → gewollt einfach; der Nutzer wählt sie mit einem Tipp.
