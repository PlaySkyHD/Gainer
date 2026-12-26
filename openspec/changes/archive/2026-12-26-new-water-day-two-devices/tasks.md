# Tasks

## 1. Neuer Wassertag auf zwei Geräten

- [x] 1.1 Tests über `SyncRepository` in `foreign_change_merge_test.dart`: Zugabe, gesetzte Menge, Obergrenze; je Fall keine wartende Änderung und ein weiterer Lauf ohne Wirkung. Rot vor der Umsetzung zeigen.
- [x] 1.2 `fixedDayAggregateTypes` um Wasser ergänzen, die Regel der Tagesübernahme in `mergeForeignChange` für neue Wassertage verwenden, Kommentare anpassen. Prüfung: Tests aus 1.1 grün.
- [x] 1.3 Eigenen Anteil bis zur Bestätigung behalten (`WaterOwnShare`), auch über spätere Eingaben. Prüfung: Tests mit mehreren fremden Ständen, Ende nach der Bestätigung und allen kurzen Folgen aus Eingabe, fremdem Stand und Pull gegen ein unabhängiges Soll, vorher rot.
- [x] 1.4 Ausdrücklich gesetzte Menge auch dann speichern, wenn sie der angezeigten entspricht. Prüfung: Schritt „dieselbe Menge setzen“ im Folgentest, vorher rot.

## 2. Abschluss

- [x] 2.1 Neue Tage aus Apple Health und mit Körpermaßen unverändert. Prüfung: bestehende Tests für zwei Geräte grün.
- [x] 2.2 Format, Analyzer, betroffene Flutter-Tests und `openspec validate new-water-day-two-devices --strict` grün.
