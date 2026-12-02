## 1. Regressionstest
- [x] 1.1 Test in `body_repository_test.dart`: lokale und bestätigte Zeile desselben Datums; Verlauf zeigt den Tag einmal, `saveCheckIn`, `updateSteps` und Ruhewerte schreiben an die bestätigte Zeile. Health-Import meldet und ändert die bestätigte Zeile. Rot vor dem Fix belegen.
- [x] 1.2 Test in `training_log_repository_test.dart`: `readCheckIns` liefert je Datum die bestätigte Zeile. Rot vor dem Fix belegen.

## 2. Umsetzung
- [x] 2.1 `day_row_selection.dart` nach `lib/data/repositories/sync/` verschieben, Importe anpassen.
- [x] 2.2 Alle Aufrufe von `_findCheckInForDay` durch `pickDayRow` ersetzen, `read()` und `TrainingLogRepository.readCheckIns()` über `onePerLocalDate` filtern.

## 3. Validierung
- [x] 3.1 `dart format`, `flutter analyze`, Tests in `test/data/body`, `test/data/nutrition`, `test/data/health`, `test/data/sync`, `test/data/training`, `test/ui/body`, `test/ui/calendar` und Trainingsstatistik/-zusammenfassung grün; `openspec validate --strict`.
