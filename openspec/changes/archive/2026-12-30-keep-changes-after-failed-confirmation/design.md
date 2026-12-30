# Design

## Context

`YearReviewViewModel` übergeht Meldungen der Quelle, solange eine eigene Änderung läuft, weil deren Ergebnis bereits den ganzen gespeicherten Stand enthält. Scheitert sie, fehlt dieses Ergebnis, und die übergangene Meldung ist verloren. `LocalYearReviewSource` schreibt nacheinander und meldet jede gespeicherte Änderung.

## Goals / Non-Goals

**Goals:** richtige Anzeige aller anderen Sätze nach einem Speicherfehler, ohne zusätzliche Lesevorgänge im Normalfall.

**Non-Goals:** Änderungen an Quelle, Oberfläche oder `YearReviewEntryViewModel`; die Übersichtskarte übergeht keine Meldung wegen eigener Änderungen.

## Decisions

- **Übergangene Meldung merken:** Eine Meldung während einer eigenen Änderung setzt `_missedChange`. Scheitert eine eigene Änderung und ist das Feld gesetzt, wird es zurückgesetzt und `load()` aufgerufen, sofern das ViewModel nicht verworfen ist. Das Ergebnis bleibt `false`.
- **Zurücksetzen nach Erfolg:** Endet die letzte eigene Änderung erfolgreich, wird das Feld zurückgesetzt. Jede erfolgreiche eigene Änderung meldet sich auch selbst; sonst lüde ein späterer einzelner Fehler unnötig neu.

Verworfen:

- Nach jedem Fehler neu laden: liest auch ohne überlappende Änderung.
- Meldungen während eigener Änderungen sofort laden: liest bei jeder eigenen Bestätigung doppelt.

## Risks / Trade-offs

- Überlappen sich zwei eigene Änderungen und scheitert die zweite, lädt der Rückblick einmal neu, obwohl er den Stand schon zeigt. Die Anzeige bleibt dabei stehen.
