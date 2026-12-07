# Design

## Context

`CaffeineCurve` (Dart und C#) rechnet bisher je Tag aus den Einträgen des Tags und des Vortags mit Minuten ab 00:00. Das Sheet zeigt eine statische `CustomPaint`-Kurve, `get_caffeine` liest `GetDaysAsync(day − 1, day)`. Das Issue #752 legt Rechenregel, Ansicht, Bewegung und MCP-Form fest (Entscheidungen E1–E12); dieses Design übernimmt sie und hält nur die technische Umsetzung fest. #753 baut auf Rechenregel, Perioden, Verlauf-ViewModel und `get_caffeine_timeline` auf.

## Goals / Non-Goals

**Goals:** eine Rechenstelle je Sprache für A, M, P, Tageslinie und `visible`; Tageswerte bleiben über `CaffeineCurve` (Tagessicht) abrufbar, damit Zeile, Sheet und `get_caffeine` ihre Form behalten; wischbarer Verlauf mit Flutter-Bordmitteln (`PageView`).

**Non-Goals:** Kennzahlen (#753), neue Einstellungen, Sommerzeitkorrektur, Widget/Live Activity, Sync-Änderungen.

## Decisions

- **`CaffeineTimeline` + Tagessicht `CaffeineCurve`.** Die Timeline hält alle Dosen als absolute Wanduhr-Minute (Kalendertag × 1440 + Minute) und `now`; sie rechnet `actualAt`/`mainAt`/`withPlannedAt` über das Fenster `t − 10 080 ≤ tᵢ ≤ t`. `CaffeineCurve` ist die Sicht auf einen Tag D (Minuten ab 00:00 von D) mit Tageslinie, Tagessumme, Schlafenszeit, `visible` und Stichproben – dieselben Eigenschaften wie bisher. Alternative (Tag-Konstruktor um mehr Vortage erweitern) verworfen: M/P brauchen `now` und Zukunftstage, das passt nur in eine tagübergreifende Struktur.
- **Kalendertag als Zahl.** Dart: Tage seit 1970 über `DateTime.utc`; C#: `DateOnly.DayNumber`. Nur Differenzen zählen, deshalb ist die Basis frei; ohne Sommerzeitkorrektur wie bisher.
- **Fixture.** Einträge mit `dayOffset` relativ zu D, optional `now` (`dayOffset`, `time`); ohne `now` liegt jetzt nach allen Einträgen und mindestens am Ende von D. Erwartete Werte: Tageswerte wie bisher, `samples` auf der Tageslinie, `lines` mit gerundeten A/M/P an Stichminuten und `exact` mit unrundem A für die Fenstergrenze.
- **Gezeichneter Wert.** Nur die App zeichnet; Werte < 0,5 mg werden als 0 gezeichnet (E1), damit die Linie sichtbar auf der Nulllinie liegt.
- **Perioden in Dart.** `CaffeinePeriod` (Zoom Tag/Woche/Monat, Startdatum) mit `start`/`end` als absolute Minute, `shift(n)`, `containing(date)`; Tag endet bei `endMinute` (24:00 bzw. Schlafenszeit + 1 h). Seitenindex = Periodenabstand zur Periode des gewählten Tags, damit `PageView` mit festem Anker arbeitet.
- **Verlauf-ViewModel.** `CaffeineHistoryViewModel` (`ChangeNotifier`) hält Zoom, sichtbare Periode, geladene Blöcke (31 Tage + 7 Tage Vorlauf je Block) und Grenzen (frühester/spätester Tag mit Koffein-Eintrag über eine neue Repository-Abfrage). Es lädt nur Blöcke, die eine angezeigte Seite braucht, und meldet Laden/Fehler je Block. Die Tageswerte oben im Sheet kommen weiter aus `NutritionViewModel.caffeineCurve` (E6).
- **Seiten-Widget.** `PageView.builder` mit `PageScrollPhysics` + `BouncingScrollPhysics` (Einrasten, Flick, Unterbrechbarkeit, elastische Ränder); Seitenanzahl aus den Grenzen. Pinch über `GestureDetector.onScale*` nur bei zwei Zeigern; Zoomwechsel und „Zu …“ über `animateToPage` bzw. eine `AnimatedSwitcher`-Überblendung ≤ 250 ms `Curves.easeOut`, bei `MediaQuery.disableAnimationsOf` `jumpToPage` ohne Überblendung. Painter-Eingaben gebündelt (Sonar S107).
- **MCP.** `get_caffeine_timeline` als neues Tool in `GainerCaffeineTools`; Bereich über `McpDates.Range` (31 Tage), Daten `GetDaysAsync(from − 7, through + 1)`; „jetzt“ aus `TimeProvider` in `McpDates.TimeZone`. `get_caffeine` liest `day − 7` bis `day + 1` (bzw. bis D für Zukunftstage reicht derselbe Bereich).

## Risks / Trade-offs

- [Werte von `get_caffeine` ändern sich für heute: spätere Einträge zählen erst ab ihrer Uhrzeit] → gewollt (E2/E3); Beschreibung und Skill nennen es.
- [Mehr gelesene Tage] → lokal aus Drift bzw. ein Bereichs-Query; Blöcke begrenzen das Nachladen.
- [Gestenkonflikt mit dem vertikal scrollenden Sheet] → `PageView` gewinnt erst bei horizontaler Bewegung (Gesture-Arena), vertikales Scrollen bleibt.

## Migration Plan

Keine Datenmigration; reine Rechen- und Darstellungsänderung. Rollback = Revert.
