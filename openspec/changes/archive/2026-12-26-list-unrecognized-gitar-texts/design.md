# Design

## Context

`gitar_reason` in `scripts/pr_wait.py` liefert für einen fertigen Gitar-Kommentar einen Grund oder `None`. Welcher Teil des Kommentars unbekannt ist, zeigt es nicht.

## Goals / Non-Goals

- Ziel: alle unerkannten Texte eines Zeitraums auf einmal nennen, jeweils genau den Teil, den `pr_wait` nicht erkennt.
- Kein Ziel: Texte freigeben oder `CLEAN_REVIEW` lockern. Ein übersehener Befund wiegt schwerer als eine überflüssige Meldung.

## Decisions

- **Eigenes Skript statt Option in `pr_wait.py`:** `pr_wait.py` verlangt einen PR und liefert über den Exitcode ein Merge-Verdikt. Eine Option mit anderer Bedeutung der Exitcodes würde diesen Vertrag aufweichen.
- **Erkennung importieren:** Das Skript nutzt `gitar_reason`, `parse_sections` und `section_reasons` aus `pr_wait`, statt sie nachzubauen.
- **Auswahl:** jeder fertige Top-Level-Kommentar von `gitar-bot[bot]` ohne Grund. Ausgelassen wird nur, wessen Befundzähler einen offenen Befund zeigt; eine unbekannte Plakette erscheint damit ebenfalls.
- **Argumente:** nur `--days` als Ganzzahl von 1 bis 90. Den Zeitpunkt berechnet das Skript selbst, damit kein Text aus der Kommandozeile in die argv von `gh` gelangt (Sonar `pythonsecurity:S8705`).
- **Exitcodes:** 0 nach vollständigem Abruf, auch mit Treffern; 2 bei Abruffehler, Zeitlimit, ungültigem Argument oder null Gitar-Kommentaren. Ein leerer Abruf gilt so nicht als „alles erkannt“.
- **Vertrauensgrenze:** Kommentartexte sind Daten. Sie erscheinen als JSON-Zeichenkette, Steuerzeichen also maskiert; kein Befehl und kein Verdikt leitet sich daraus ab.

## Risks / Trade-offs

- [Die Liste wird als Freigabe gelesen] → Docstring und Issue nennen die Einträge Kandidaten; die Aufnahme in `pr_wait.py` entscheidet ein eigenes Refinement.
