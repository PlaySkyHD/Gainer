# Tasks

## 1. Vertrag und Zustandslogik (Swift, geteilt)

- [x] 1.1 `GainerWatchState` um `setPosition`, `setCount`, `setsDone`, `isWarmup`, `nextIsNewExercise`, `allSetsDone`, `hasSets`, `activeEnergyKcal`, `distanceMeters` (optional, Schema 1), `GainerWatchCommandType` um `adjustRest`/`endRest` und `GainerWatchMessage` um `deltaSeconds` erweitern; XCTest in `WatchScreenTests` für Kodierung alter und neuer Felder in beide Richtungen und Befehl mit `deltaSeconds`; Prüfung `swiftc -typecheck` im `swift:6.1`-Container, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“
- [x] 1.2 Neue Datei `ios/Shared/GainerWatchScreen.swift` mit `make(state:phoneReachable:workoutRunning:heartRate:now:)` für alle Zustände aus dem Design (Satz bereit, ohne Vorwert, Aufwärmen, Pause laufend/angehalten, nächste Übung, alle erledigt, keine Übung, Cardio laufend/pausiert/ohne Puls, Erholung, Ruhemessung, nicht erreichbar, altes iPhone), Steuerseite, Fußzeile, Barrierefreiheitstexte und `refreshAt`; in `project.pbxproj` für Runner und GainerWatch eintragen; XCTest `WatchScreenTests` je Zustand; Prüfung `python3 scripts/check_ios_sources.py`, Ausführung derselben Fälle im `swift:6.1`-Container, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“

## 2. Watch-App

- [x] 2.1 `WatchViews.swift` neu gliedern: `WatchRootView` (Leerlauf unverändert), `WatchSessionView` mit `NavigationStack`, `TabView(selection:)` im Seitenstil, Rücksprung auf die Hauptseite, Hauptseite je Fall, Steuerseite, Fußzeile, Satzpunkte, Zonenband, `isLuminanceReduced`, `@ScaledMetric`/`minimumScaleFactor`, Scrollen in Bedienungshilfen-Größen und VoiceOver-Elemente; `WatchPhoneLink.perform(_:)` mit `adjustRest`/`endRest`; Prüfung zeilenweises Review und `swiftc -parse`, CI-Job „iOS Simulator build“ (Watch-Target baut)

## 3. iPhone nativ und Pigeon

- [x] 3.1 `PlatformWatchState` um die neuen Felder und `PlatformWatchCommand` um `deltaSeconds` erweitern, Pigeon neu erzeugen und formatieren; `NativeWatchConnectivity.watchState(from:)` übernimmt Satzpunkte nur konsistent und Uhrwerte nur plausibel, `receive` reicht `deltaSeconds` durch; XCTest für Übernahme, inkonsistente Satzpunkte, unplausible Werte und Befehl mit `deltaSeconds`; Prüfung `dart format --set-exit-if-changed`, `flutter analyze`, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“

## 4. Dart

- [x] 4.1 `WatchSetState`/`WatchState`/`WatchCommand` erweitern, Adapter `platformWatchState` und `watchCommandFrom` (nur ±15 s für `adjustRest`); Adapter-Tests in `pigeon_watch_platform_test.dart`
- [x] 4.2 Domänenregel `lastRecordedBlockId` in `workout_rules.dart`; Unit-Tests (nach Satzzeit, ohne Satzzeit nach Reihenfolge, laufende Eingabe zählt nicht, leeres Training)
- [x] 4.3 `WatchValueThrottle` (Rundung, 10-s-Fenster, Nachreichen per Timer, Reset bei neuer Session); Unit-Tests mit fester Uhr und Test-Timer
- [x] 4.4 `WatchSessionCoordinator` füllt Satzpunkte, Aufwärmen, Übungswechsel, `hasSets`/`allSetsDone` und gedrosselte Uhrwerte (Training aus `watchEnergyFor`, Cardio aus `liveWatchMetrics` und neuem `CardioSessionController.liveMeasuredDistanceMeters`) und führt `adjustRest`/`endRest` über den Pausentimer aus; Coordinator-Tests (Satzpunkte, Abhaken am iPhone, laufende Eingabe, Aufwärmen, Übungswechsel, alles erledigt, leeres Training, Uhrenergie und Drosselung, Cardio-Distanz, ±15 s, Pause beenden, angehaltener Timer, fremde Session-ID, ohne Timer)

## 5. Abschluss

- [x] 5.1 Gesamtprüfung: `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, betroffene Testdateien, `python3 scripts/check_dart_cognitive_complexity.py`, `python3 scripts/check_ios_sources.py`, `swiftc -parse` für geänderte Swift-Dateien, `openspec validate watch-oberflaeche-je-zustand --strict`
- Nach dem Merge, außerhalb dieses Changes (braucht Gerät oder Simulator): Bildschirmfotos der Zustände 1–13 auf 41 und 45 mm mit Standard- und größter Schrift, VoiceOver und abgedunkelt (Gerät oder Simulator), Vergleich mit der Beschreibung in #821; im PR und im Abschlussbericht als offen ausweisen
