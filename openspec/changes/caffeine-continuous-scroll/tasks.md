# Tasks

## 1. Ausschnitt-Modell

- [x] 1.1 `CaffeineWindow` in `lib/domain/models/nutrition/caffeine_window.dart` statt `caffeine_period.dart` (Länge, Mitteltag, gezählte Tage, Clamp, Ausschnitt des gewählten Tags, Zoom mit Mitte und Ausnahme, Schritt). Prüfung: `test/domain/nutrition/caffeine_window_test.dart` (Mittagsregel 12:00/12:01, Clamp bei kurzem Verlauf, Zoom, Schritt) ersetzt `caffeine_period_test.dart`.

## 2. ViewModel

- [x] 2.1 `CaffeineHistoryViewModel` auf `window`, Grenzen in Minuten, `settle`, `setZoom`, `showSelected`, `step`, Vorladen und `metrics()` über gezählte Tage umstellen. Prüfung: Tests „liest nur Blöcke um den gewählten Tag“ und Kennzahlen in `test/ui/nutrition/caffeine_history_test.dart`.

## 3. Zeichnen

- [x] 3.1 `caffeineChartData` über Minutenbereich, `caffeineWindowTitle`, `caffeineWindowLabel`, Painter mit absoluten Achsen, Tageswechsel mit Datum, Schlafenszeit-Beschriftung links der Linie, fester Y-Achsen-Painter; Kennzahlen-Überschrift aus gezählten Tagen. Prüfung: Widget-Tests Linien, Mitternacht und Titel.

## 4. Durchgehender Streifen

- [x] 4.1 `_TimelineStrip` statt `_PeriodPages`: Scrollbereich mit iOS-Schwung ohne Einrasten, Painter am Controller, Skalenanimation nach dem Ausrollen, Mitteltag-Notifier, Lade-/Fehlerüberlagerung; „Zu …“, Zoom (Segment, Pinch) und VoiceOver anbinden. Prüfung: Widget-Tests zu den Kriterien 1–14 aus #774 in `test/ui/nutrition/caffeine_history_test.dart` (Fling ohne Einrasten in allen Stufen, Grenzen, Öffnen inkl. Schlafenszeit 01:00, Skala während Ziehen konstant und danach angepasst, reduzierte Bewegung, Titel, Kennzahlen, „Zu …“, Zoom, vertikales Ziehen, Laden/Fehler, Semantics, Textgröße 1,3/1,5/2,0).
- [x] 4.2 Review-Befunde: Sprünge während des Ausrollens vom sichtbaren Beginn aus, Tageslänge folgt geänderter Schlafenszeit, Skala des neuen Streifens sofort, Ladeanzeige für den sichtbaren Ausschnitt. Prüfung: Tests „„Zu …“ während des Ausrollens“ und „geänderte Schlafenszeit bei offenem Sheet“.

## 5. Goldens und Prüfungen

- [ ] 5.1 `nutrition_caffeine_golden_test.dart` umstellen (Tag über Mitternacht, Woche mit Kennzahlen, Monat, Sheet in Textgröße 2,0) und lokal mit `flutter test --tags golden` ohne Laufzeitfehler ausführen; Referenzbilder über `goldens.yml` (x86-64) erzeugen.
- [x] 5.2 `flutter analyze`, `dart format --set-exit-if-changed lib test`, `python3 scripts/check_dart_cognitive_complexity.py`, `flutter test --reporter failures-only test/ui/nutrition test/domain/nutrition` grün.
