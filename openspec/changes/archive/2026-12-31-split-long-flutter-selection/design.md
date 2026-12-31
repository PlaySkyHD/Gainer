# Design

## Context

Das Skript gibt Pfade und einen Testbefehl aus. `failures-only` zeigt bis zum Ende keinen Fortschritt, ein abgebrochener Lauf ist nicht auswertbar. `apps/mobile/tool/test_shard.py` verteilt die Testdateien in der CI schon nach Dateigröße.

## Goals / Non-Goals

**Goals:** lange Auswahl erkennen, in Teile unter dem Zeitlimit zerlegen, nach einem Abbruch nur unfertige Teile wiederholen.

**Non-Goals:** CI-Shards, automatische Wiederholung, Auswertung je Testdatei.

## Decisions

- **Aufteilung nach Dateien, nicht mit `--total-shards`.** Flutter übersetzt mit `--total-shards` jede Datei in jedem Teil. Gemessen mit Flutter 3.47.7 an 119 Tests: ganzer Lauf 72 s, zwei `--total-shards`-Läufe zusammen 132 s, zwei Läufe mit je der halben Dateiliste zusammen 66 s.
- **`shards()` aus `test_shard.py` importieren.** Dieselbe Verteilung wie in der CI, ohne Kopie und ohne neue Abhängigkeit.
- **Dateiliste je Teil im Temp-Verzeichnis**, gelesen mit `$(cat …)`. So stehen nicht alle Pfade in jedem Befehl. `mkdtemp` trennt parallele Worktrees.
- **Schwelle 100 Dateien.** `test/ui/training` hat 105 Testdateien und dauert über 10 Minuten. Der Vorschlag im Hinweis ist aufgerundet Dateien / 100, mindestens 2.
- **Wiederaufnahme je Teil.** Der JSON-Bericht eines fertigen Teils endet mit einem Ereignis `done` und `success: true`; bei einem Abbruch fehlt es.
- **Nur vorhandene Dateien verteilen.** Die festen Pfade bei einer Änderung in `lib/ui/core` können gelöscht sein; `shards()` braucht die Dateigröße.
- **Keine leeren Teile, keine Sonderzeichen.** Dateien mit Größe 0 erhöhen die Last nicht, `shards()` kann dann leere Teile liefern; das Skript lässt sie weg, weil `flutter test` ohne Pfad die ganze Suite startet. Dateinamen, die die Shell bei `$(cat …)` zerlegt oder ersetzt, beenden `--shards` mit Exit 2.

## Risks / Trade-offs

- Die Dateigröße schätzt die Laufzeit nur grob → der Hinweis verlangt weiter `run_in_background` je Teil.
- Temp-Verzeichnisse bleiben liegen → klein, und die Berichte werden nach dem Lauf gebraucht.
