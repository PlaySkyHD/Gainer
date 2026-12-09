# Tasks

## 1. Vertrag und iPhone (Swift)

- [x] 1.1 `ios/Shared/GainerWatchContracts.swift`: Zustand und Nachrichten als Codable, Kodierung als JSON-`Data`. Prüfung: `swiftc -parse`, Review.
- [x] 1.2 Pigeon: `PlatformWatchAvailability`, `PlatformWatchState`, `PlatformWatchCommand`, `PlatformHeartRateVariability`, Methoden `readWatchAvailability`, `startWatchWorkout`, `updateWatchState`, `takeWatchCommands`, `requestHeartRateVariabilityAuthorization`, `readLatestHeartRateVariability`, Flutter-API `MobileWatchFlutterApi`; neu generiert und formatiert. Prüfung: Pigeon-Drift in der CI.
- [x] 1.3 `NativeWatchConnectivity.swift` (WCSession, Start der Watch-App, Empfang Puls/Befehle, Senden Zustand), `NativeHeartRateVariability.swift`, `GainerMobilePlatform+Watch.swift`, Anmeldung in `AppDelegate`. Prüfung: `swiftc -parse`, Review Zeile für Zeile, CI-Build.
- [x] 1.4 `NativeHeartRateMonitor.swift`: Quelle `apple-watch` ohne Bluetooth, Watch-Werte in dieselbe Pipeline, Verbindungszustand aus dem Alter des letzten Werts. Prüfung: XCTest `WatchHeartRateSourceTests`, CI.
- [x] 1.5 `NativeHealthActivity.swift`: Workouts der Watch-App gelten als eigene. Prüfung: XCTest, CI.

## 2. Watch-App

- [x] 2.1 Target `GainerWatch` in `project.pbxproj` (Sources, Resources, Konfigurationen, Abhängigkeit, „Embed Watch Content“), `Info.plist`, Entitlements, `PrivacyInfo.xcprivacy`, App-Icon. Prüfung: `python3 scripts/check_ios_sources.py`, CI-Simulator-Build.
- [x] 2.2 SwiftUI-App: App-Delegate (`handle(_:)`), Workout-Manager (`HKWorkoutSession`, `HKLiveWorkoutBuilder`, `discardWorkout`), Telefonverbindung, Ansichten Cardio, Krafttraining, Ruhemessung, Erholung, Leerlauf. Prüfung: `swiftc -parse`, Review, CI-Build.

## 3. App (Dart)

- [x] 3.1 Port `watch_platform.dart`, Adapter `pigeon_watch_platform.dart`. Prüfung: Unit-Test der Zuordnung.
- [x] 3.2 Sensorwahl mit „Apple Watch“ und Erklärung; Watch-Verfügbarkeit im Cardio-Controller. Prüfung: Widget-Test mit Fake-Quelle, Gurt-Tests unverändert grün.
- [x] 3.3 `WatchSessionCoordinator`: Zustand für Cardio, Erholung, Ruhemessung, Krafttraining; Start der Watch-App; Befehle „Satz erledigt“ und „Beenden“ mit Prüfung der Session-ID. Prüfung: Unit-Tests der Befehle und des Zustands.
- [x] 3.4 Cardio-Beenden von der Uhr (ab 60 s direkt, darunter Frage in der Live-Ansicht), Live-Ansicht übernimmt eine anderswo begonnene Erholung. Prüfung: Controller- und Widget-Test.
- [x] 3.5 Krafttraining: Pulsanzeige im Kopf, Satz erledigt über das angemeldete ViewModel, Beenden über den Trainingsscreen. Prüfung: Widget-Tests.
- [x] 3.6 Ruhemessung mit der Uhr: SDNN-Pfad, Kennzeichnung, ohne SDNN nur Ruhepuls; `recordRestingMeasurement` mit optionaler HRV. Prüfung: Controller-, Widget- und Repository-Tests.

## 4. CI, Datenschutz, Doku

- [x] 4.1 `Verify-Mobile.ps1` (Simulator-Build mit Geräte-ID, Prüfung der eingebetteten Watch-App), `mobile.yml` (drittes Profil, Prüfung, Export, IPA-Identität, Aufräumen), `sonar-app.yml`. Prüfung: Workflow-Tests unter `tests/skills`, CI.
- [x] 4.2 Runner-`NSHealthShareUsageDescription` um HRV, Datenschutzerklärung (`deploy/Caddyfile`), MCP-Texte zur HRV-Methode, Apple-Developer-Doku und README. Prüfung: Backend-Tests der geänderten MCP-Texte.
- [x] 4.3 Checks: `flutter analyze`, `dart format`, Komplexität, `check_ios_sources.py`, `swiftc -parse`, betroffene Tests; `openspec validate --specs --strict` nach dem Archivieren.

## 5. Review-Nachbesserung

- [x] 5.1 Beenden von der Uhr bei offenem Trainingsscreen: die Shell holt den Screen nach vorn und reicht das Beenden einen Frame später an den Screen weiter; ein ohne Wahl geschlossener Dialog merkt das Beenden erneut vor. Prüfung: Coordinator-Test, Widget-Tests unter der echten Shell (offener und geschlossener Screen, Rückkehr über die Live Activity, Puls im Kopf mit und ohne Quelle).
- [x] 5.2 Ruhemessung mit der Uhr: Startzeit erst nach der Anmeldung an der Uhr, Abbrechen und Verlassen während der Anmeldung beenden die Uhr. Prüfung: Controller-Tests.
- [x] 5.3 „Auf der Uhr beenden“, wenn das iPhone nicht erreichbar ist. Prüfung: XCTest, `swiftc -parse`, CI.
- [x] 5.4 MCP-Texte: Methode je HRV-Wert ist nicht gekennzeichnet, Trends nach Quellwechsel nur grob lesen. Prüfung: `ConnectorFlowTests`.
