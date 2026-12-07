# Tasks

## 1. Bausteine und reine Funktionen

- [x] 1.1 `GainerProgressBar` reicht `animateFromZero` an `GainerScale` durch (Standard false); Prüfung: Tests aller Nutzer (`grep -rl GainerProgressBar lib test`) grün.
- [x] 1.2 `week_review_visuals.dart`: Stufen (`weekReviewLevel`), Zellart für Zielstatus, Streifenzeilen (entfallen bei `null`-Bereich, kein Streifen ohne sieben Tage), Kacheln der Karte, Tagesdetail- und VoiceOver-Texte; Unit-Tests inkl. `max = 0`, genau `max`, kleinste Werte, 2.000/8.000/12.000 → 1/3/4, leere Tagesliste.

## 2. Karte „Deine Woche“

- [x] 2.1 Kacheln (Icon, Leitzahl, Beschriftung, Skala/Zusatz) im 2×2-Raster, > 1,5 einspaltig; Fallback-Text ohne Kachel; Trainingsstreifen nur mit Training; Karte bleibt eine Taste mit Sätzen und Trainingstagen im VoiceOver-Label, × separat.
- [x] 2.2 Widget-Tests: volle Woche (4 Kacheln, Streifen, kein Satz), nur Gewicht, nur Schritte (Fallback), Training ohne Ziel, ohne Vorwochenvolumen, Tippen auf Kachel/Streifen öffnet, Semantik, Textskalierung 1,3/1,5/2,0.

## 3. Sheet „Wochenrückschau“

- [x] 3.1 Satzblock entfernen; Tagesstreifen mit Zeilenbeschriftung (über der Zeile ab > 1,5), Spalten als Tasten mit Auswahlring, Haptik und Semantik (`selected`); Detailzeile; Auswahl aufheben bei erneutem Tippen und Wochenwechsel.
- [x] 3.2 Abschnitte mit Icon und Leitzahl/Skala (Training, Ernährung, Gewicht, Cardio, Schritte, Wasser) und Nebenzeilen; Skalen mit `animateFromZero`, ohne wochenabhängige Keys.
- [x] 3.3 Widget-Tests: kein Satzblock, Streifenzeilen nach Datenlage, Tagesauswahl/Abwahl/Wochenwechsel, Haptik, „Keine Einträge“, Semantik der Spalten, `disableAnimations` (Skala sofort am Ziel), Füllen von 0 beim ersten Aufbau, kein Neu-Füllen beim Wochenwechsel, Textskalierung 1,3/1,5/2,0.

## 4. Goldens und Abschluss

- [x] 4.1 Goldens Karte und Sheet (hell/dunkel, Textgröße 2,0) mit festem Zeitpunkt aktualisiert; lokal `flutter test --tags golden` ohne Laufzeitfehler, Referenzen über `goldens.yml`.
- [x] 4.2 `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, `python3 scripts/check_dart_cognitive_complexity.py`, Tests `test/ui/week_review`, `test/ui/calendar` grün; `openspec validate add-week-review-visual --strict` grün; `graphify update .`.
