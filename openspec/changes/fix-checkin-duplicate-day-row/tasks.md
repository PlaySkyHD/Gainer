## 1. Regressionstest
- [x] 1.1 Test in `body_repository_test.dart`: lokale und bestätigte Zeile desselben Datums; Verlauf zeigt den Tag einmal, `saveCheckIn`, `updateSteps` und Ruhewerte schreiben an die bestätigte Zeile. Rot vor dem Fix belegen.

## 2. Umsetzung
- [x] 2.1 `day_row_selection.dart` nach `lib/data/repositories/sync/` verschieben, Importe anpassen.
- [x] 2.2 Alle Aufrufe von `_findCheckInForDay` durch `pickDayRow` ersetzen, `read()` über `onePerLocalDate` filtern.

## 3. Validierung
- [x] 3.1 `dart format`, `flutter analyze`, Tests in `test/data/body`, `test/data/nutrition`, `test/data/health`, `test/data/sync` grün; `openspec validate --strict`.
