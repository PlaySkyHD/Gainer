# Design

## Context

`planReminders` berechnet alle Erinnerungen rein, `ReminderScheduler` plant sie über `NativeReminders.swift` als lokale Mitteilungen in Ortszeit. Der Jahresrückblick entsteht nur aus lokalen Daten.

## Goals / Non-Goals

Ziel ist eine Mitteilung je Jahr, auch wenn die App erst später im Januar geöffnet oder aktualisiert wird. Kein Versand über den Server.

## Decisions

- **Lokale Mitteilung statt APNs.** Ein Server-Push bräuchte Geräte-Tokens, Versand und eine Datenschutzänderung, ohne dass der Server mehr wüsste.
- **Standard je Art.** `ReminderKind` trägt den Standard „an/aus“. Fehlt der Eintrag in gespeicherten Einstellungen, gilt er; ältere Einstellungen bleiben erhalten.
- **Einmal je Jahr über einen Merker.** `yearReview:notice` hält den geplanten Zeitpunkt in Ortszeit. Ist er vorbei, gilt die Mitteilung als gekommen, denn iOS meldet einer beendeten App die Zustellung nicht. Entfällt die Planung vorher (aus, keine Erlaubnis, Abmelden), löscht die App ihn, damit das Nachholen wieder greift. Verworfen: täglich neu planen, bis der Rückblick geöffnet ist; das würde nerven.
- **Merker nach dem Planen schreiben.** Scheitert das Planen, gilt weiter der Termin, der nativ noch geplant ist; ohne einen holt der nächste Auslöser es nach. Von einem vergangenen Termin bleibt der Tagesanfang, damit eine zurückspringende Ortszeit (Reise nach Westen) keine zweite Mitteilung auslöst.
- **Geöffnet merken.** `yearReview:seenYear` schreibt `openYearReview` für jeden Weg. × auf der Karte erledigt den Anlass ebenfalls.
- **Lesen nur im Zeitraum.** Trainingstage liest das Repository nur vom 19. Dezember bis 31. Januar, da die Erinnerung bei allen an ist.
- **Öffnen über die Shell.** `onRouteRequested` fordert den Rückblick beim `MobileShellViewModel` an; `_ActiveWorkoutOpener` öffnet ihn im nächsten Bild über `pushSingleInstance`. Beim Kaltstart holt er eine schon wartende Anfrage nach dem ersten Bild ab.

## Risks / Trade-offs

- Schaltet jemand Mitteilungen in iOS ab, ohne die App vor dem Termin wieder zu öffnen, gilt die Mitteilung als gekommen. Die Karte in der Übersicht erscheint trotzdem.
- Wer die App vom 19. Dezember bis zum Termin nie öffnet, bekommt sie erst nach dem nächsten Öffnen im Januar.
- Endet die Sitzung, während die App nicht läuft, entfernt der nächste Start die Mitteilung ohne Zugriff auf den Merker des Kontos. Meldet sich der Nutzer erst nach dem Termin wieder an, gilt sie als gekommen.
- Kommt die Mitteilung bei beendeter App und reist der Nutzer vor dem nächsten Öffnen am selben Tag nach Westen, kann sie ein zweites Mal kommen; iOS meldet einer beendeten App die Zustellung nicht.
