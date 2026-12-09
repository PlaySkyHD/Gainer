# Proposal

## Why

Die Apple Watch lässt sich in Gainer nicht als Pulsquelle wählen: Gainer sucht nur Bluetooth-Pulsgurte mit dem Heart Rate Service 0x180D, den die Uhr nicht sendet. Wer mit der Uhr trainiert, hat in Cardio, Ruhemessung und Krafttraining keinen Live-Puls und muss für jede Bedienung zum iPhone greifen (Issue #788). Der archivierte Change `2026-10-24-add-cardio-heart-rate-tracking` hatte die Uhr ausdrücklich ausgeschlossen.

## What Changes

- Neues watchOS-Target `GainerWatch` (SwiftUI, watchOS 10+), eingebettet in die iOS-App. Es startet automatisch, wenn auf dem iPhone eine Cardio-Einheit, eine Ruhemessung oder ein Krafttraining beginnt und die Uhr als Pulsquelle gewählt ist (`HKHealthStore.startWatchApp(toHandle:)`). Auf der Uhr läuft eine `HKWorkoutSession` mit `HKLiveWorkoutBuilder`; die Pulswerte gehen per WatchConnectivity ans iPhone. Die Uhr verwirft ihr eigenes Workout (`discardWorkout`), damit in Apple Health keine Dublette entsteht.
- Die Uhr spiegelt und steuert nur die laufende Einheit des iPhones: Cardio zeigt Puls, Zone und Dauer und bietet „Beenden“; Krafttraining zeigt Puls, aktuelle Übung mit Satz, Ziel, Pausentimer und bietet „Satz erledigt“ und „Beenden“. Keine Pause und keine Distanz für Cardio (gibt es auf dem iPhone nicht, Folge-Idee #789), kein Start nur auf der Uhr.
- „Beenden“ von der Uhr: Cardio ab 60 s speichert ohne Nachfrage, darunter stellt das iPhone seine übliche Frage (verwerfen/speichern). Krafttraining endet wie in der App (Fehlwerte-Dialog auf dem iPhone, sonst direkt).
- iPhone: „Apple Watch“ als zweite Pulsquelle in der Sensorwahl, nur wenn die Uhr gekoppelt und Gainer darauf installiert ist, sonst mit kurzer Erklärung. Die Uhr liefert Messwerte in dieselbe Pipeline wie ein Gurt (Sequenz, Zeit, bpm, keine RR-Intervalle).
- Krafttraining: kleine Pulsanzeige im Kopf des Trainingsscreens, solange eine Quelle verbunden ist; keine Speicherung.
- Ruhemessung mit der Uhr: Ruhepuls ist der Median der Live-Werte; HRV ist der jüngste `heartRateVariabilitySDNN`-Wert aus Apple Health der letzten 24 h, gekennzeichnet als „HRV (SDNN, Apple Watch)“ mit Hinweis, dass er mit RMSSD vom Gurt nicht direkt vergleichbar ist. Ohne SDNN wird nur der Ruhepuls übernommen.
- Der Workout-Import überspringt Workouts der Gainer-Watch-App (Bundle-ID `<App-ID>.watchkitapp`).
- Signing/CI: Watch-Bundle-ID `$(IOS_BUNDLE_ID).watchkitapp` (`IOS_WATCH_BUNDLE_ID`), drittes Provisioning-Profil `IOS_WATCH_PROVISIONING_PROFILE_BASE64` mit Prüfung wie beim Widget; der Simulator-Build baut die Watch-App mit.
- Datenschutz: eigenes `PrivacyInfo.xcprivacy` der Watch-App, Health-Texte, Ergänzung der Datenschutzerklärung und der MCP-Texte zur HRV-Methode.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: neue Anforderungen „Apple Watch als Pulsquelle“, „Watch-App während Cardio“, „Ruhemessung mit der Apple Watch“, „Workouts der Gainer-Watch-App nicht importieren“.
- `training-session`: neue Anforderungen „Puls im Trainingsscreen“ und „Apple Watch im Krafttraining“.
- `ios-app`: neue Anforderung „Watch-App in Build und Signierung“.

## Impact

- iOS: neues Target `GainerWatch` (5 Swift-Dateien, Info.plist, Entitlements, PrivacyInfo, Assets), gemeinsamer Vertrag `ios/Shared/GainerWatchContracts.swift`, im Runner `NativeWatchConnectivity.swift`, `NativeHeartRateVariability.swift`, `GainerMobilePlatform+Watch.swift`; kleine Ergänzungen in `NativeHeartRateMonitor.swift` (Watch-Quelle), `NativeHealthActivity.swift` (Importfilter), `AppDelegate.swift`, `project.pbxproj`.
- Pigeon `mobile_platform_api.dart`: neue Klassen und Methoden am Ende, neue Flutter-API `MobileWatchFlutterApi`.
- Dart: neuer Port `watch_platform.dart`, Adapter `pigeon_watch_platform.dart`, `WatchSessionCoordinator`; Anpassungen in Cardio-Controller, Sensorwahl, HRV-Messung, Live-Screen, Workout-Screen und `BodyRepository.recordRestingMeasurement` (HRV optional).
- CI: `mobile.yml` (Signier-Job), `Verify-Mobile.ps1` (Simulator-Build mit Geräte-ID), `sonar-app.yml` (Quellen).
- Externe Voraussetzung vor dem Merge: App-ID und Distribution-Profil der Watch-App, Secret `IOS_WATCH_PROVISIONING_PROFILE_BASE64` im Environment `ios-beta`.
- Kein Server-Vertrag, keine Migration, kein Sync-Protokoll.
