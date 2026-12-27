# Tasks

## 1. Eigener Anteil nach der Tagesübernahme

- [x] 1.1 Tests über `SyncRepository` in `foreign_change_merge_test.dart` mit fremdem Tag unter anderer ID: gesetzte Menge und Zugabe bei mehreren fremden Ständen, angezeigte Menge setzen (auch bei gleicher ID), Ende nach der Bestätigung, gesendeter Body ohne lokale Schlüssel, alle kurzen Folgen gegen das unabhängige Soll. Rot vor der Umsetzung zeigen.
- [x] 1.2 `adoptLocalDay` legt den Anteil des lokalen Wassertags mit der gezogenen Version ab; Doc-Kommentare an `_waterOwnShareKey`, `WaterOwnShare` und `adoptLocalDay` anpassen. Prüfung: Tests aus 1.1 grün.

## 2. Abschluss

- [x] 2.1 Übrige Tagesressourcen unverändert. Prüfung: bestehende Tests in `test/data/sync` und `test/data/nutrition` grün.
- [x] 2.2 Format, Analyzer, betroffene Flutter-Tests und `openspec validate water-day-adoption-own-share --strict` grün.
