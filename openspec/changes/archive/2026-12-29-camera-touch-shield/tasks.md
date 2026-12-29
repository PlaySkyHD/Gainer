# Tasks

- [x] 1.1 Widget-Tests für offene Kamera (Hintergrund, Ecke, Wischen, „Zurück“, je Schätzung und Etikett; Scanner; Abbruch) schreiben; ohne den Fix rot. Prüfung: `flutter test test/ui/nutrition/nutrition_camera_sheet_test.dart`.
- [x] 1.2 `cameraOpen` im `NutritionViewModel` und Schließschutz im Sheet. Prüfung: Tests aus 1.1 und `nutrition_capture_abandoned_test.dart` grün, `flutter analyze` sauber.
- [x] 1.3 `GainerFlutterViewController` mit Filter, Storyboard, Projektdatei und XCTests. Prüfung: `swiftc -parse`, `python3 scripts/check_ios_sources.py`, CI-Job „iOS Simulator XCTest“.
