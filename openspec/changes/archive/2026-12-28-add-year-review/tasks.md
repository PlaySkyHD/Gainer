# Tasks

## 1. Domäne

- [x] 1.1 Regel für auffällige Sätze in `set_outliers.dart`. Prüfung: `test/domain/training/set_outliers_test.dart` mit Grenzen knapp darunter und genau darauf, Aufwärm- und Dropsätzen, 7 und 8 Vergleichswerten.
- [x] 1.2 Karten und Bedingungen in `year_review.dart`. Prüfung: `test/domain/insights/year_review_test.dart` mit Grenzen, Gleichständen, Jahresgrenze unter `TZ=Europe/Berlin` und Property-Test mit festem Seed für entfernte Sätze.

## 2. Daten

- [x] 2.1 `year_review_source.dart` mit Merker und Bestätigungen. Prüfung: `test/data/repositories/insights/year_review_source_test.dart` für Neustart, zweites Konto, Wertänderung, unlesbaren Merker und parallele Bestätigungen.
- [x] 2.2 `year_review_share_service.dart`. Prüfung: Löschen nach Erfolg und Fehler in `year_review_share_service_test.dart`.

## 3. Oberfläche

- [x] 3.1 Prüfseite und ViewModel. Prüfung: Widget-Tests für „Stimmt so“ mit „Rückgängig“, Korrektur, Speicherfehler, Lade- und Fehlerzustand.
- [x] 3.2 Kartenfolge und Grafiken. Prüfung: Widget-Tests für Blättern, Unterbrechen, reduzierte Bewegung, Semantik, Textgrößen 1,3, 1,5 und 2,0 auf 320 pt; Kontrast aller Farbpaare; je Karte ein Golden.
- [x] 3.3 Karte in der Übersicht und Zeile in der Statistik. Prüfung: Widget-Tests mit fester Uhr am 31. Dezember, 1. Januar, 31. Januar und 1. Februar, 4 und 5 Trainingstagen, ×.
- [x] 3.4 Bild teilen und `Info.plist`. Prüfung: Test auf 1080 × 1920 Pixel, Doppeltipp und Fehlertext; `plutil`-Lesbarkeit im CI-Job „iOS build“.

## 4. Abschluss

- [x] 4.1 MCP-Ausnahme in `backend.instructions.md` eintragen. Prüfung: Abgleich mit der Spec „Nur in der App“.
- [x] 4.2 `flutter analyze`, `lints.dart`, kognitive Komplexität, betroffene Tests laut `scripts/affected_flutter_tests.py` und `tools/openspec/openspec.sh validate add-year-review --strict` ohne Befund.
