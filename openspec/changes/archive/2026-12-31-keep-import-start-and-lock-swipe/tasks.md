# Tasks

## 1. Beginn merken

- [x] 1.1 Widget-Tests „ein gewählter Beginn übersteht das erneute Öffnen“ und „ohne eigene Wahl folgt der Beginn dem Datum“ in `training_import_review_test.dart`. Prüfung: Der erste ist ohne Fix rot.
- [x] 1.2 `startChosen` in `ImportedWorkoutTime` und im Sheet lesen und zurückgeben. Prüfung: Tests aus 1.1 grün.

## 2. Laden zeigen

- [x] 2.1 Widget-Test mit 10 Bildern und angehaltener Auswahl in `training_import_screen_test.dart`: genau eine Ladeanzeige und das Label „Andere Bilder wählen, lädt“. Prüfung: ohne Fix rot.
- [x] 2.2 `isLoading` an „Andere Bilder wählen“. Prüfung: Test aus 2.1 grün.

## 3. Übernahme beim Wischen sperren

- [x] 3.1 Widget-Tests für Tippen 40 ms nach dem Loslassen und für das abgebrochene Wischen in `training_import_review_test.dart`. Prüfung: Der erste ist ohne Fix rot.
- [x] 3.2 `GainerSwipeNotification` in `GainerSwipeToDelete` melden und im Prüfschirm je Plan auswerten. Prüfung: Tests aus 3.1 und alle bestehenden Tests in `test/ui/training_import` grün.
- [x] 3.3 Einen verschobenen Plan außerhalb des Bildes am Leben halten und Ids entfernter Pläne verwerfen. Prüfung: Tests „ein verschobener Plan außerhalb des Bildes …“ und „ein über das Menü entfernter Plan …“ sind ohne Fix rot, danach grün.

## 4. Gesamtprüfung

- [x] 4.1 `flutter analyze`, `dart format`, Konventions- und Komplexitätsprüfung sowie die von `affected_flutter_tests.py` gewählten Tests ausführen. Prüfung: alles grün, keine Golden-Datei geändert.
