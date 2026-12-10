# Tasks

## 1. Dart

- [x] 1.1 `RestTimerController`: beim Ablauf im Vordergrund immer `alerts.playSound(soundId)` und Haptik, ohne Berechtigungsabfrage; im Hintergrund kein Ton; Tests in `rest_timer_controller_test.dart` (Ton mit und ohne Berechtigung, gewählte Sound-Id, kein Ton im Hintergrund), rot vor dem Fix beobachtet
- [x] 1.2 Ersatzton: scheitert `playSound` des gewählten Tons im Vordergrund, spielt der Controller `RestTimerSound.systemId` (`FakeRestTimerAlerts.failing`); Test in `rest_timer_controller_test.dart`, rot vor dem Fix beobachtet

## 2. Swift

- [x] 2.1 `TimerSoundSession` mit `TimerAudioSessionControlling` in `NativeTimerSounds.swift`: `.playback`, `[.mixWithOthers, .duckOthers]`, Marke je Ton, Freigabe mit `.notifyOthersOnDeactivation` nur für die jüngste Marke; `NativeTimerSounds.play` erzeugt den Player vor der Aktivierung, nutzt sie und gibt nach Ende, Dekodierfehler oder Startfehler frei; XCTest in `RunnerTests.swift` (Kategorie, Optionen, Aktivierung, Freigabe, abgelöste Marke, doppelte Freigabe); Prüfung `swiftc -parse`, zeilenweises Review, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“
- [x] 2.2 `TimerNotificationDelegate.presentationOptions`: Timer `[.banner, .list]`, Cardio unverändert `[.banner, .sound, .list]`; XCTest in `RunnerTests.swift` angepasst, `CardioTests.swift` unverändert grün; Prüfung `swiftc -parse`, CI-Job „iOS Simulator XCTest“

## 3. Abschluss

- [x] 3.1 Gesamtprüfung: `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, betroffene Testdateien, `python3 scripts/check_dart_cognitive_complexity.py`, `openspec validate timer-ton-vordergrund --strict`
- Nach dem Merge, außerhalb dieses Changes (braucht Gerät): Hörprobe im Stummmodus, mit Musik und mit Siri-Ankündigung über AirPods; im PR und im Abschlussbericht als offen ausweisen
