# Design

## Context

Trainingsanalyse (`TrainingAnalysis.compute`) und Rhythmus (`TrainingScheduleProjection`) liegen lokal vor und rechnen offline. `CalendarDayView` baut die Panels von heute. Die Karte „Deine Woche“ hat schon einen lokalen, nicht synchronisierten Merker über die Metadaten des `LocalSyncStore`.

## Goals / Non-Goals

**Goals:** höchstens ein begründeter Hinweis, offline, ohne die Übersicht zu bremsen.

**Non-Goals:** neue Kennzahlen, Serverrechnung, Verlauf der Hinweise.

## Decisions

- **Reine Regel `dayHint`** in der Domäne: Eingaben Projektion, Analyse, laufendes Training, Schalter; Ergebnis ein Hinweis oder `null`. Der Plan von heute folgt aus der Projektion. Ohne Uhr und Speicher, damit alle Ränge testbar sind. Es entstehen keine Schwellen: Deload, Schlafbremse und Stagnation kommen aus der Empfehlung, 7 Tage aus `actionsFor`.
- **Projektion aus dem Kalender, Analyse aus dem `DayHintViewModel`:** Der verpasste Tag verschwindet so im selben Bild, in dem die Übersicht das nachgeholte Training zeigt. Die Analyse rechnet nach dem ersten Bild und nur neu, wenn sich Trainings (samt lokalem Tag), Gewicht oder Schlaf der Check-ins, Katalog, Körperziele oder der Tag geändert haben. Passt ihr Tag nicht zur Projektion, fehlt die Karte bis zur neuen Rechnung.
- **Laufendes und beendetes Training:** Solange ein Training läuft, wird nicht gerechnet. Nach dem Ende bleibt die Karte weg, bis der neue Stand gelesen ist; damit blitzt kein alter Hinweis auf.
- **Fehler:** Lässt sich die Analyse nicht rechnen, bleibt nur „Verpasst“ möglich. Konnten die Trainings des Kalenders nicht gelesen werden, fehlt die Karte ganz, sonst gälten erledigte Tage als verpasst.
- **Merker `dayHint:dismissedDay`** = `JJJJ-MM-TT` des angezeigten Tages, Vergleich auf Gleichheit. Schlägt das Speichern fehl, gilt er bis zum Neustart im Speicher.
- **Verdrahtung ohne neuen Parameter an `CalendarScreen`:** Alle Quellen hängen schon an `training` und `activeWorkout.restSettings`; `mobile_shell.dart` bleibt unverändert. In `CalendarDayView` fassen `activeWorkout` und `onResume` ein Record zusammen, weil beide nur gemeinsam wirken und die Parameterzahl (S107) nicht wachsen darf.
- **Wochentag:** „vom Montag“ gilt wie bei `scheduleDayShort` innerhalb von sechs Tagen; vor genau 7 Tagen steht das Datum, sonst läse sich der Wochentag als heute.
- Verworfen: Hinweise im Jetzt-Panel (überlädt die Hauptaktion), mehrere Karten (keine klare Priorität), Rechnung auf dem Server (muss offline gehen).

## Risks / Trade-offs

- [Jedes Neuladen liest den Verlauf ein weiteres Mal] → gleiche lokale Abfragen wie die Wochenrückschau; die teure Rechnung entfällt bei gleichen Eingaben.
- [Zeitzonenwechsel verschiebt „heute“] → Der Merker gilt je Kalendertag; ein anderer lokaler Tag prüft neu.
