# Tasks

## 1. Typvertrag und native Anfrage (Swift)

- [x] 1.1 `apps/mobile/ios/Shared/GainerHealthTypes.swift` mit `phoneRead`, `phoneShare`, `watchRead`, `watchShare` und den benannten Teilmengen (Check-in, Aktivitätsimport, HRV, Cardio) anlegen und in `Runner.xcodeproj/project.pbxproj` für Runner und GainerWatch eintragen; prüfen mit `python3 scripts/check_ios_sources.py` und `swiftc -parse`, Build in der CI (Mobile CI „iOS Simulator build“).
- [x] 1.2 `NativeHealthKit`: `requestHealthAuthorization()` und `healthAuthorizationPending()` aus dem Vertrag; `cardioShareTypes` durch `GainerHealthTypes.cardioShare` ersetzen; die Methoden für Gewicht lesen, Check-in, Workout schreiben und Cardio schreiben entfernen. `NativeHealthActivity.requestActivityImportAuthorization`/`readTypes` und `NativeHeartRateVariability.requestAuthorization` entfernen, die HRV-Abfrage liest ihren Typ aus dem Vertrag. Prüfen mit `git grep -n "requestAuthorization(" apps/mobile/ios` (genau ein HealthKit-Aufruf im Runner) und `swiftc -parse`; XCTest in der CI (Mobile CI „iOS Simulator XCTest“).
- [x] 1.3 `WatchWorkoutManager.start` fragt `GainerHealthTypes.watchShare`/`watchRead` an; prüfen mit `git grep` (genau ein Aufruf im Watch-Target) und `swiftc -parse`, Build in der CI.
- [x] 1.4 Swift-Tests in `RunnerTests`/`WatchTests`: `phoneRead`/`phoneShare` enthalten genau die Typen aus dem Issue, jede Teilmenge liegt darin, `watchRead`/`watchShare` sind Puls bzw. Workout; Lauf in der CI (Mobile CI „iOS Simulator XCTest“).

## 2. Pigeon-Schnittstellen

- [x] 2.1 `pigeons/mobile_platform_api.dart` um `requestHealthAuthorization` und `healthAuthorizationPending` erweitern, die alten Anfragemethoden entfernen; `pigeons/health_activity_api.dart` ohne `requestActivityImportAuthorization`; Dart und Swift mit `dart run pigeon` neu erzeugen und formatieren, `GainerMobilePlatform(+Watch).swift` anpassen; prüfen mit `dart format --set-exit-if-changed lib test pigeons` und dem Bindings-Vergleich der CI (Mobile CI „Flutter format, bindings and analysis“).

## 3. Dart-Dienst und Ports

- [x] 3.1 Port `HealthAuthorizationPlatform` in `platform_ports.dart`, `HealthPlatform` implementiert ihn; Anfragemethoden aus `HealthPlatform`, `CardioHealthPlatform`, `HealthWorkoutSyncPlatform`, `HealthActivityPlatform` und `WatchPlatform` entfernen; Pigeon-Adapter anpassen; prüfen mit `test/data/services/platform/pigeon_native_features_platform_test.dart`, `pigeon_health_activity_platform_test.dart` und `flutter analyze`.
- [x] 3.2 `HealthAuthorization` (`request()`, `pending()`, `status()`, gemeinsames laufendes Future, beide Merker nach der Anfrage, Meldung nach jeder Anfrage) mit neuem Test `test/data/health/health_authorization_test.dart`: ein Lauf für gleichzeitige Aufrufe, kein Aufruf bei `pending()` false, kein Aufruf ohne Apple Health, Merker gesetzt, Fehler beim Merken bricht nicht ab, vier Zustände von `status()`, Meldung auch nach einem Fehler.

## 4. Auslöser umstellen

- [x] 4.1 Check-in-Koordinator, `HealthReviewCoordinator` (Gewichtsimport, Workout-Export) und `HealthWeightSync.setEnabled` nutzen `HealthAuthorization`; Tests in `test/data/body/check_in_health_coordinator_test.dart`, `test/data/body/health_review_coordinator_test.dart` und `test/data/health/health_weight_sync_test.dart` (genau eine Anfrage nach mehreren Auslösern, keine Anfrage bei Start und Rückkehr, Abbrechen des Export-Dialogs fragt nicht).
- [x] 4.2 `HealthActivityImporter.requestAccessAndRun`, `HealthWorkoutAutoExporter.afterUserFinished` (zwei schnell beendete Einheiten → eine Anfrage, verweigertes Workout fragt nicht), `CardioHealthExporter` (manueller Export) und `WatchSessionCoordinator.beginMeasurement` nutzen `HealthAuthorization`; Tests in `test/data/health/health_activity_importer_test.dart`, `health_workout_auto_exporter_test.dart`, `test/data/cardio/cardio_repository_test.dart` und `test/data/services/native/watch_session_coordinator_test.dart`.
- [x] 4.3 `MobileAuthController` erzeugt eine `HealthAuthorization` je Konto-Scope mit beiden Installationsmerkern und reicht sie an alle Auslöser und an „Mehr → Apple Health“; Tests: alle Auslöser des Kontos teilen dieselbe Instanz, keine Anfrage beim Öffnen des Kontos (`test/data/services/mobile_auth_controller_test.dart`); nach einer Anfrage über einen anderen Auslöser läuft der Aktivitätsimport ohne Nutzeraktion (`health_activity_importer_test.dart`).

## 5. Abschnitt „Verbindung“

- [x] 5.1 `HealthConnectionSection` ganz oben in `health_review_screen_cupertino.dart` mit den drei Zuständen, Aktion, Ladeindikator, Fehlertext und Neu-Lesen bei Rückkehr und nach jeder Anfrage; Widget-Tests in `test/ui/body/health_connection_section_test.dart` (drei Zustände, ohne Apple Health kein Abschnitt, Rückkehr liest ohne Dialog neu, Tippen und Doppeltipp fragen einmal, Anfrage eines anderen Auslösers aktualisiert, Fehlertext, Textgröße 1,3 und 2,0 ohne Überlauf).
- [x] 5.2 Goldens `health_review_screen_*` mit dem Abschnitt aktualisieren (x86-64-Linux, `flutter test --tags golden test/ui/body/health_review_screen_test.dart --update-goldens`) und die übrigen Health-Screen-Tests (`health_workout_auto_export_toggle_test.dart`, `health_review_weight_auto_import_test.dart`) grün halten.

## 6. Abschluss

- [x] 6.1 `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, `python3 scripts/check_dart_cognitive_complexity.py`, `python3 scripts/check_ios_sources.py` und die betroffenen Testordner (`test/data/health`, `test/data/body`, `test/data/services`, `test/ui/body`, `test/ui/cardio`) grün.

## Workflow follow-up

- Nach dem Merge auf einem Gerät (TestFlight): frische Installation, Check-in öffnen → ein Blatt mit allen Typen; danach Aktivität übernehmen, Training beenden, Ruhemessung → kein Blatt.
