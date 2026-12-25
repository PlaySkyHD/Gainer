## Context

Der Rhythmus ist eine Sync-Ressource je Nutzer; jede Mutation trägt den vollen Stand. Das Wochenziel gibt es nur in der Reihenfolge, frühere Ziele speichert niemand. App und Server rechnen die Vorschau getrennt nach einer gemeinsamen Fixture. Alle Produktentscheidungen stehen mit Quelle im Issue #1192.

## Goals / Non-Goals

**Goals:** Serie und Pause offline und gleich in App und Server; keine Datenverluste mit älteren Apps.

**Non-Goals:** siehe Proposal.

## Decisions

### D1 Daten am Rhythmus

`breaks: [{from, through}]`, aufsteigend, ohne Überlappung oder Berührung, höchstens 200. `goalHistory: [{throughWeek, goal}]`: Montag der letzten Woche, für die das Ziel galt, `goal` 1 bis 7 oder null, streng aufsteigend, höchstens 520. `weeklyGoal` gilt für alle Wochen danach. So steht das heutige Ziel nur an einer Stelle. Verworfen: eigene Ressource (ohne Rhythmus hat eine Pause keine Wirkung, zwei Ressourcen müssten zusammen geschrieben werden), Berechnung nur auf dem Server (offline nicht möglich), heutiges Ziel für alle Wochen (ein höheres Ziel ließe die Serie verschwinden).

Im Code heißt die Pause `break` bzw. `TrainingBreak`, weil `paused` schon die durch Verschieben freien Tage meint.

### D2 Zielwechsel von `alt` zu `neu` in Woche `w`

1. `alt = neu`: nichts.
2. Letzter Eintrag mit `throughWeek ≥ w − 1 Woche`: In dieser Woche wurde schon gewechselt. Der Verlauf bleibt; hat der Eintrag denselben Wert wie `neu`, entfällt er.
3. Sonst Eintrag `{w − 1 Woche, alt}`; über 520 entfällt der älteste.

Das erste Ziel überhaupt hinterlässt damit `{w − 1 Woche, null}`. Ohne diesen Eintrag sähe ein in derselben Woche korrigiertes erstes Ziel (5, dann 3) wie ein langjähriges Ziel 5 aus und gälte für alle früheren Wochen (Review Runde 1).

Ein Wechsel des Modus ist ein Wechsel von oder zu null.

### D3 Serie

Ziel einer Woche: Eintrag mit dem kleinsten `throughWeek ≥ Woche`, sonst `weeklyGoal`. Hat der allererste Eintrag kein Ziel, gilt für seine Wochen das Ziel danach, damit das erste Ziel auch rückwärts gilt. Rückwärts ab der gefragten Woche bis zur Woche des ersten Trainingstags: Ziel null weiter, Trainingstage ≥ Ziel zählt, laufende Woche weiter, Pausentag weiter, sonst Ende. Trainingstage zählen wie beim Wochenziel.

### D4 Vorschau

`ScheduledTrainingStatus.onBreak` ersetzt `planned` und `missed` an Pausentagen; `ScheduleDay.isBreak`. `onBreak` gilt nicht als anstehend, daraus folgen Tagesart, Erinnerung, Kalendermarke und „nächstes Training“ ohne eigene Regeln. Die Projektion prüft Pausen als Letztes, deshalb bleibt der Rhythmus unverändert und das Löschen stellt alles wieder her.

### D5 Server

Zwei Kindtabellen wie Slots und Verschiebungen, ohne Backfill: ohne Verlauf gilt das heutige Ziel für alle Wochen. Die Serie liest nur Startzeiten beendeter Trainings in einer eigenen Abfrage, damit Ernährung und Kalender nicht mehr laden.

### D6 Sync

`TrainingSchedule` verlangt die neue Protokollversion. Damit schreibt keine ältere App den Rhythmus ohne die Felder, und ein fehlendes Feld in einem alten lokalen Stand heißt „leer“. Beim Zusammenführen gelten beide Listen je als ein Wert, wie Ausnahmen; eine Pause verträgt sich mit einem neuen Rhythmus der anderen Seite. TLA+-Modell unberührt: keine der dort genannten Stellen ändert sich.

### D7 MCP

`save_training_break(from, through, replacesFrom?)` und `delete_training_break(from)`. Anlegen ohne Berührung einer vorhandenen Pause braucht keine Bestätigung und ist von Natur aus idempotent.

## Risks / Trade-offs

- Ältere Apps können den Rhythmus bis zum Update nicht synchronisieren. Trainings verlangen seit #1189 ohnehin das neueste Protokoll.
- Eine rückwirkende Pause macht verpasste Tage zu Ruhetagen und ändert damit das angezeigte Tagesziel dieser Tage. Das Sheet nennt es; gespeicherte Ziele bleiben.
- Lokale Tage: Gerät in der App, Europe/Berlin auf dem Server, wie beim Wochenziel.

## Migration Plan

Additive Tabellen. Ein Zurückrollen des Servers verliert nur die neuen Listen.

## Open Questions

Keine.
