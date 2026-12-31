# Design: Screenshot-Import

## Context

Gainer wertet Bilder schon für Mahlzeiten und Etiketten über das Backend aus, je Anfrage genau eines. Issue #1338 enthält das bestätigte Design der Ansichten, Anweisung und Schema der Erkennung sowie die Messung vom 31.12.2026.

## Goals / Non-Goals

Ziele und Abgrenzung stehen im Proposal. Der Import soll fehlende Werte sichtbar lassen statt sie zu schätzen.

## Decisions

### API und AI-Integration

- `POST /api/v1/training/screenshot-imports`, `multipart/form-data`, Feld `images` (1 bis 10), 24 MB. Fehler als `ProblemDetails` mit `code`: 400, 403, 422 `no_training_found`, 429 `daily_budget_exhausted`, 502, 503, 504.
- Reihenfolge: Zustimmung, Anzahl, Bilder bereinigen, Kontingent, Anbieter. Ungültige Bilder verbrauchen keinen Import, ein gescheiterter Anbieteraufruf schon.
- Eine Anfrage enthält alle Bilder mit „Image n of m:“ und den Katalog als nummerierte Liste. Das Modell gibt nur Nummern zurück; der Server übersetzt sie in Übungs-IDs. Eine Anfrage je Bild verbindet Plan und Training schlechter und schickt den Katalog mehrfach.
- Anweisung und Schema stammen unverändert aus dem Erkennungstest des Issues. Inhaltliche Änderungen verlangen eine Wiederholung des Tests.
- Der Import nutzt 8000 Ausgabetoken über einen optionalen Parameter; die übrigen Funktionen behalten den Konfigurationswert. `status` ungleich `completed` ist eine ungültige Antwort.
- Der Server prüft nach dem Schema: Wert außerhalb des Bereichs wird leer, ein Datum gilt nur mit vierstelliger Jahreszahl im Bildtext, gültig und nicht in der Zukunft. Nicht zugeordnete Bilder stehen in `unassignedImages`, auch solche der Art `other` und vom Modell ausgelassene: Der Nutzer soll erfahren, dass ein Bild nichts beitrug (Szenario „Bild ohne Plan“).
- Das Kontingent liegt wie bei den übrigen KI-Funktionen im Arbeitsspeicher und beginnt nach einem Neustart neu.

### UI

- Eigener Bereich `training_import` mit ViewModel. Der Entwurf ist eine reine Klasse in `lib/domain/models/training`; sie entscheidet offene Punkte, Umrechnung und Ergebnis.
- Eigene Übungen gehen nicht an den Server; die App gleicht offene Namen lokal ohne Groß-/Kleinschreibung ab.
- Beginn 12:00 und Dauer 60 Minuten sind änderbare Vorgaben, weil Screenshots sie selten zeigen. Ein Datum, dessen Training noch nicht vorbei sein kann, wählt der Nutzer neu.
- Ein Datum ist nur Pflicht, wenn aus den Sätzen ein Training werden kann. „Letztes Training nicht übernehmen“ lässt die Zeile stehen, damit der Nutzer es wieder einschalten kann.
- Ein leerer oder zu langer Planname zählt als offener Punkt „Planname“, weil der Server ihn ablehnt. Ohne ihre letzte Übung entfällt ein Plan.
- Eine Zuordnung gilt auch für andere offene Übungen mit demselben Namen im Bild, damit eine eigene Übung nur einmal entsteht. „+“ entfällt in der Übungsauswahl des Imports, weil es sofort speichern würde.

### Lokale Persistenz und Sync

- `TrainingLogRepository.importTraining` schreibt eigene Übungen, Pläne und Trainings in einer Transaktion über `commitMutations`, mit aufsteigender Anlagezeit für die Outbox. Neue Ressourcentypen entstehen nicht.

### Native Schicht

- `chooseImages(limit)` mit `PHPicker`, Reihenfolge der Auswahl, JPEG mit längster Seite 2048 px und höchstens 2 MB je Bild.

Verworfen: Texterkennung auf dem iPhone (ordnet Tabellen fremder Apps nicht zuverlässig zu); freie Übersetzung der Übungsnamen (erzeugt Namen, die es im Katalog nicht gibt).

RAG und Analytics sind nicht betroffen; neue Dependencies gibt es nicht.

## Risks / Trade-offs

- Echte Apps können schlechter lesbar sein als die nachgebauten Testbilder → Prüfung vor der Übernahme, Nachweis nach Merge mit echten Screenshots.
- Eine Fantasieübung kann einer ähnlichen zugeordnet werden → die Zeile zeigt den Namen aus dem Bild, jede Zuordnung ist änderbar.
