# Proposal

## Why

Gainer meldet sich nur bei Pausen und Cardio. An ein geplantes Training, den Check-in oder die Wochenrückschau muss der Nutzer selbst denken (#1152). Künftig kann er bis zu drei Erinnerungen einschalten, die nur kommen, wenn wirklich etwas offen ist. Teil der privaten Kernjourney (Training, Körper).

## What Changes

- Neue Seite „Erinnerungen“ unter „Mehr“ mit Schalter und Uhrzeit für Training, Check-in und Wochenrückschau; alles ist anfangs aus.
- Die App plant lokale Mitteilungen höchstens 14 Tage im Voraus und nur für offene Anlässe. Erledigtes entfernt sie wieder.
- iOS fragt erst beim ersten Einschalten nach der Erlaubnis; ohne Erlaubnis zeigt die Seite den Weg in die iOS-Einstellungen.
- Ein Tipp auf die Mitteilung öffnet Training, das Check-in-Formular von heute oder die Übersicht von heute.
- Sitzungsende und Kontowechsel entfernen alle Erinnerungen.

## Capabilities

### New Capabilities

- `reminders`: Einschalten, Anlass, Texte, Vorausplanung und Kontobindung der lokalen Erinnerungen.

### Modified Capabilities

- `ios-app`: neue Anforderung „Mitteilung öffnet den passenden Bereich“.

## Impact

- App: Einstellungen und Planung in der Domäne, `ReminderScheduler`, Seite und Zeile in „Mehr“, Route `overview`, Quelle `notification`.
- Nativ: `NativeReminders.swift`, neue Pigeon-Methoden, Weitergabe des Tipps an `NativeRouteDispatcher`.
- Backend, API, Datenmodell, Sync-Protokoll: keine Änderung.
- MCP: Geräte-Einstellung ohne Sync, daher Ausnahme 4 in `backend.instructions.md`.
- Security und Datenschutz: Mitteilungen entstehen auf dem iPhone; Texte nennen höchstens den Plannamen, keine Messwerte. Kein neuer Empfänger und keine neue Datenart beim Betreiber; Datenschutzseite und Privacy-Manifeste bleiben gültig.
- Keine Breaking Changes.

### Non-Goals

- Push vom Server, Synchronisation der Einstellungen, Erinnerungen an Mahlzeiten oder Wasser, Aktionen in der Mitteilung, Apple Watch als eigenes Ziel.
- Erinnerungen an Cardio-Einheiten und an freie Trainings ohne Rhythmus.
