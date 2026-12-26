# Tasks

## 1. Pausentimer

- [x] 1.1 Pause erst nach gespeichertem Satz, auch bei abgeschlossener Eingabe und eingetragenen Aufwärmsätzen; Prüfung: `workout_view_model_test.dart` und `live_set_command_runner_test.dart`
- [x] 1.2 Trainingseinstellungen und Pausenvorgaben vor dem ersten Satz laden; Prüfung: `workout_view_model_test.dart`

## 2. Training und Befehle

- [x] 2.1 Befehle während „Beenden“ warten lassen; Prüfung: `workout_view_model_test.dart`
- [x] 2.2 Training und Verlauf nach dem Zusammenführen neu laden, ungespeicherte Eingaben behalten; Prüfung: `exercise_merge_test.dart`
- [x] 2.3 Verlauf von Live-Aktivität und Uhr an Training und Übungs-IDs binden; Prüfung: `training_live_activity_coordinator_test.dart` und `watch_session_coordinator_test.dart`

## 3. Live-Aktivität und iOS

- [x] 3.1 Erreichtes Pausenende als abgelaufen senden und nach Ablehnung sofort neu senden; Prüfung: `training_live_activity_coordinator_test.dart`
- [x] 3.2 „−“ und „+“ für den Satz des laufenden Befehls sperren; Prüfung: `LiveSetTests.swift` (CI-Job „iOS Simulator XCTest“)
- [x] 3.3 Warten auf das Entsperren im Vordergrund absichern; Prüfung: XCTest mit austauschbarer Prüfung (CI-Job „iOS Simulator XCTest“)
- [x] 3.4 Kommentar zur Detailfreigabe berichtigen; Prüfung: `git grep -n "erscheinen dort nie" -- apps/mobile/lib` ohne Treffer

## 4. Abschluss

- [x] 4.1 Format, Analyzer, Lints, Komplexität und betroffene Flutter-Tests grün
