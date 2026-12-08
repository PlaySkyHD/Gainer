# Design

## Context

Der Koffeinverlauf (#752, #753) besteht aus `_PeriodPages` mit `PageView.builder`. Jede Seite zeichnet eine Periode (`CaffeinePeriod`: Kalendertag, Woche Mo–So, Kalendermonat) mit eigener Y-Skala. `PageView` rastet ein. Das vollständige fachliche und technische Design mit Formeln steht in #774 („Soll – fachliches Design“, „Technisches Design“). Betroffen ist nur die UI-Schicht der App und ein reines Domänenmodell; lokale Persistenz, Sync, API, Backend und MCP bleiben unverändert.

## Goals / Non-Goals

**Goals:**
- Ein durchgehender, frei wischbarer Streifen je Zoomstufe mit fester Y-Achse und Skalenanpassung nach dem Ausrollen.
- Kein Widget-Rebuild pro Scroll-Frame; der Painter zeichnet nur den sichtbaren Ausschnitt.
- Formeln für Ausschnitt, gezählte Tage, Mitteltag, Clamp und Zoom als reines, unit-getestetes Modell.

**Non-Goals:**
- Rechenregel, Fixtures, Backend, MCP, neue Zoomstufen oder freier Zoom.

## Decisions

- **Modell `CaffeineWindow`** (`lib/domain/models/nutrition/caffeine_window.dart`, ersetzt `caffeine_period.dart`): `zoom`, `start`, `length` in absoluten Minuten. `lengthOf(zoom, dayEndMinute)`: Tag = Kurvenende des gewählten Tags, Woche 10 080, Monat 43 200. `middleDay = ⌊(start + length/2) / 1440⌋`, `countedFirstDay = ⌈(start − 720) / 1440⌉`, `countedDayCount` 7 bzw. 30 (Tag: 1), `clamp(left, right)` (bei `right − left < length` gilt `start = right − length`), `atSelected(zoom, selectedDay, length)` (Tag: 00:00; sonst Mittag in der Mitte), `zoomTo(target, length, selectedDay)` (gleiche Mitte; zu „Tag“ der gewählte Tag, wenn sichtbar), `shift(count)`.
- **ViewModel:** `window`, `bounds` (L, R in Minuten; R mindestens 00:00 des gewählten Tags + Tageslänge), `minStart`/`maxStart`, `settle(start)` (nach dem Ausrollen), `setZoom`, `showSelected`, `step(±1)` (Sprünge gehen vom gerade sichtbaren Beginn aus, den der Streifen über `attachVisibleStart` meldet, und zählen `jumps` hoch), `canStep`, `loadOf(from, to)`, `ensureLoaded(from, to)`, `retry(from, to)`, `metrics()` über die gezählten Tage. Ändert sich das Kurvenende des gewählten Tags (Schlafenszeit), passt `window` die Länge an; der Streifen ist je Zoomstufe und Länge neu. Vorladen `[start − länge, start + 2·länge)`. Blocklogik unverändert.
- **Zeichnen:** `caffeineChartData(timeline, window)` nimmt einen Ausschnitt und rechnet einen Schritt darüber hinaus. `CaffeineChartPainter` liest den Ausschnittsbeginn bei jedem Frame aus einer Funktion (Offset des Scroll-Controllers), die Skala aus einem `ValueListenable<double>` und zeichnet Gitter, absolute Achsbeschriftungen, Tageswechsel, Schlafenszeiten, „Jetzt“, Toleranz und Linien. Die Linien entfallen, solange ein Block des Ausschnitts nicht geladen ist. `CaffeineYAxisPainter` zeichnet die feste Y-Beschriftung.
- **Widget `_TimelineStrip`:** `Stack` aus fester Y-Achse, `CustomPaint` (repaint: Controller und Skala) und `SingleChildScrollView` (horizontal, `BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())`) mit transparentem Inhalt der Breite `Fläche + (maxStart − minStart) · pxProMinute`. Offset 0 entspricht `minStart`. `ScrollEndNotification` ruft `settle` und animiert die Skala (`AnimationController` 250 ms, `Curves.easeOut`, vom aktuellen Wert; `ScrollStartNotification` hält sie an). Programmatische Fensterwechsel (Zoom, „Zu …“, VoiceOver) erkennt der State an `jumps` und fährt mit `animateTo` 250 ms bzw. bei reduzierter Bewegung `jumpTo` dorthin.
- **Mitteltag:** `ValueNotifier<int>` im Strip, gemeldet nur bei Änderung; Titel und „Zu …“ in „Tag“ hören darauf. Woche/Monat-Titel, Legende und Kennzahlen folgen `window` nach dem Ausrollen; die Lade-/Fehlerüberlagerung bewertet den sichtbaren Ausschnitt bei jedem Mitteltag-Wechsel.
- Alternativen (verworfen, siehe #774): `PageView` ohne Einrasten (Skalen und Ränder bleiben), volles `CustomPaint` über die ganze Breite, eigenes `Scrollable`.
- Keine neue Dependency.

## Risks / Trade-offs

- [Probenberechnung pro Frame] → Nur sichtbarer Bereich ± ein Schritt (höchstens etwa 360 Punkte im Monat); Dosen-Summe über das 7-Tage-Fenster bleibt klein.
- [Ein Rebuild während des Ausrollens könnte die Position zurücksetzen] → Der Strip bewegt den Controller nur bei einem neuen Sprung (`jumps`), nie wegen `settle`.
- [Goldens auf ARM nicht vergleichbar] → Erzeugung über `goldens.yml` auf x86-64.
