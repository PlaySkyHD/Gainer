# Tasks

## 1. Geteilter Swift-Code

- [x] 1.1 `GpsFix`, `GpsTrackPoint`, `GpsTrackFilter` aus `Runner/native/GpsTrackRecorder.swift` nach `ios/Shared/GpsTrackFilter.swift` verschieben, beide Targets kompilieren sie; Prüfung: `scripts/check_shared_swift.sh`, bestehende `GpsTrackRecorderTests` (CI „iOS Simulator XCTest“)
- [x] 1.2 `ios/Shared/GainerWatchRecording.swift`: Dateiformat Schema 1, Aufnahme über den Filter, Pause, aktive Dauer, Abschluss nach Absturz, Live-Werte und GPS-Zustand; Tests in `RunnerTests/WatchRecordingTests.swift` über `scripts/check_shared_swift.sh`

## 2. Watch-App

- [x] 2.1 `WatchOutdoorRecorder`: Workout-Sitzung draußen, Standort, Pause, Ende, Verwerfen des Workouts, Sicherung alle 10 s, Wiederaufnahme; Prüfung: `swiftc -parse`, CI „iOS Simulator build“
- [x] 2.2 `WatchRecordingStore` und Übergabe per `transferFile`, Empfang der Bestätigung in `WatchPhoneLink`; `WatchPhoneLink.apply` beendet keine eigene Aufzeichnung; Prüfung: `swiftc -parse`, CI
- [x] 2.3 Ansichten laut Entwurf (Leerlauf mit Start und wartenden Einheiten, Standort aus, Hauptseite, Pause, Steuerseite, kurze Einheit, Ende), Haptik und Ansage; Anzeige-Modell `GainerWatchRecordingScreen` mit Tests in `RunnerTests/WatchRecordingTests.swift` über `scripts/check_shared_swift.sh`; Views: CI „iOS Simulator build“
- [x] 2.4 Watch-`Info.plist` (Standorttext, `UIBackgroundModes` `location`, Health-Texte) und `PrivacyInfo.xcprivacy` (genauer Standort); neue Dateien in `Runner.xcodeproj/project.pbxproj`; Prüfung: `python3 scripts/check_ios_sources.py`, XML-Prüfung mit Python `plistlib`
- [x] 2.5 Grenzen der Uhraufzeichnung: Ende in der Pause zum Pausenbeginn, höchstens 24 h, ab 200 Pausen kein „Pause“ (`canPause`), kurze Einheit bleibt bis „Speichern“ offen und wird nach Neustart verworfen; Tests in `RunnerTests/WatchRecordingTests.swift` über `scripts/check_shared_swift.sh`

## 3. iPhone nativ und Pigeon

- [x] 3.1 Pigeon: `takeWatchRecordings`, `confirmWatchRecording`, FlutterApi `MobileWatchRecordingFlutterApi.watchRecordingsAvailable`; neu generieren und formatieren; Prüfung: CI „Flutter format, bindings and analysis“
- [x] 3.2 `NativeWatchConnectivity`: Empfang von Dateien in den Eingang, ID-Prüfung, Lesen, Bestätigen per `transferUserInfo`; Swift-Tests für Eingang in `RunnerTests/WatchTests.swift` (CI „iOS Simulator XCTest“)

## 4. Dart

- [x] 4.1 `CardioFinish.build` aus `_finishedSession` herauslösen, Controller nutzt es; Tests: bestehende Cardio-Tests grün, Import-Tests (4.2) laufen über dieselbe Funktion
- [x] 4.2 `WatchRecording.tryParse` und Umwandlung in `CardioDraft` plus Punkte; Unit-Tests (gültig, ohne Strecke, unlesbar, > 24 h, ungleiche Spalten)
- [x] 4.3 `WatchRecordingPlatform` mit Pigeon-Umsetzung und `WatchRecordingImporter` (neu, doppelt, gelöscht auch vor dem Sync über gemerkte IDs, unlesbar); Verdrahtung im Konto-Scope; Tests mit Fake-Plattform und In-Memory-Datenbank

## 5. Texte und Datenschutz

- [x] 5.1 `/datenschutz` in `deploy/Caddyfile` (Abschnitte „Apple Watch“ und „Standort“) und `SECURITY.md` (Standort, Apple-Watch-App); Prüfung: `git grep` auf den Spec-Satz
- [x] 5.2 MCP-Texte `GainerCardioTools.cs` (`hasTrack`), `GainerMcpGuidance.cs`, Skill `fitness-data-principles`; Prüfung: `dotnet build` des API-Projekts (kein Test prüft den Wortlaut)

## 6. Abschluss

- [x] 6.1 `flutter analyze`, betroffene Flutter-Tests (`scripts/affected_flutter_tests.py`), `dart format`, Lints (`tools/dart-complexity/lints.dart`), Komplexitätscheck
- [x] 6.2 `tools/openspec/openspec.sh validate watch-outdoor-recording --strict`

## Workflow follow-up

- Gerätetest nach Merge (TestFlight): 15 min Lauf ohne iPhone, Handgelenk senken, Übergabe, genau ein Workout in Apple Health.
