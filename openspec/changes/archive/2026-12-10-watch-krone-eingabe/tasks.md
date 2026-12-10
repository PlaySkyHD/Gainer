# Tasks

## 1. Vertrag und Eingabelogik (Swift, geteilt)

- [x] 1.1 `GainerWatchSetInput` und `GainerWatchState.setInput` sowie `GainerWatchMessage.weightKg`/`repetitions`/`editedAtMs` (optional, Schema 1) in `GainerWatchContracts.swift`; XCTest für Kodierung alter und neuer Felder in beide Richtungen, unbekannte `exerciseKind` und Nachricht ohne bzw. mit Werten; Prüfung `swiftc -typecheck` und Testlauf im `swift:6.1`-Container, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“
- [x] 1.2 Neue Datei `ios/Shared/GainerWatchSetDraft.swift`: Entwurf aus `setInput`, Pflichtwerte je Übungsart, Fokus-Start, Skalen kg/lb/Wdh., `turn` mit Einrasten in Drehrichtung, Grenzen samt Hinweisen und Rücksetzen, erste Raste auf leerem Feld, `step` für VoiceOver, Formatierung („82,5“, „176“), VoiceOver-Werte, Übernahmeregel `adopting`; in `project.pbxproj` für Runner und GainerWatch eintragen; XCTest `WatchSetDraftTests` (neue Datei im RunnerTests-Target) für jede Regel; Prüfung `python3 scripts/check_ios_sources.py`, Testlauf im `swift:6.1`-Container, CI-Jobs wie 1.1
- [x] 1.3 `GainerWatchScreen.make` mit Entwurf: `Main.setEntry` (Satzpunkte, Position, Zeile „zuletzt …“/Hinweis/„Mit Krone einstellen“, Felder je Übungsart, Fokus-Start), „Satz erledigt“ nur mit Pflichtwerten, `refreshAt` bis zum Ende des Hinweises; ohne Entwurf unverändert; XCTest in `WatchScreenTests` für Ansichten 1–10 einschließlich VoiceOver-Texten, nicht erreichbarem iPhone und altem iPhone (ein ausstehender Befehl sperrt den Knopf weiter in der View wie in #821); Prüfung wie 1.2

## 2. Watch-App

- [x] 2.1 `WatchPhoneLink`: Entwurf je Satz-ID nur im Speicher, Übernahmeregel bei jedem Zustand, `turn`/`step` mit Uhrzeit, „Satz erledigt“ mit `weightKg`, `repetitions` und `editedAtMs` nur mit Entwurf; Prüfung zeilenweises Review, `swiftc -parse`, CI-Job „iOS Simulator build“
- [x] 2.2 `WatchViews.swift`: `WatchSetEntryView` mit Feldern nebeneinander bzw. untereinander (Bedienungshilfen-Größen), `focusable`/`@FocusState`, Umrandung, `digitalCrownRotation` am Rohwert, `accessibilityAdjustableAction`, Ansage der Hinweise, `isLuminanceReduced`, `minimumScaleFactor(0.7)`; Hauptseite reicht Entwurf und Aktionen durch; Prüfung zeilenweises Review, `swiftc -parse`, CI-Job „iOS Simulator build“

## 3. iPhone nativ und Pigeon

- [x] 3.1 Pigeon `PlatformWatchSetInput`, `PlatformWatchState.setInput`, `PlatformWatchCommand.weightKg`/`repetitions`/`editedAtUtcEpochMilliseconds`; neu erzeugen und formatieren; `NativeWatchConnectivity.watchState(from:)` übernimmt `setInput` nur für Krafttraining mit Satz-ID und nur plausible Startwerte, `receive` reicht die Werte durch und verwirft nicht endliche Gewichte; XCTest in `WatchTests` dafür; Prüfung `dart format --set-exit-if-changed`, `flutter analyze`, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“

## 4. Dart

- [x] 4.1 `previousSetText` nach `previous_values.dart` verschieben (Satzzeile unverändert); `WatchSetInput` in `WatchSetState`, Werte in `WatchCommand`, Adapter `platformWatchState`/`watchCommandFrom`; Tests in `pigeon_watch_platform_test.dart` und bestehende Satzzeilen-Tests grün
- [x] 4.2 `WorkoutViewModel.applySetValues` (Ersetzen bzw. nur leere Felder, `settleSet` zuerst, Gewicht bei Übungen ohne Gewicht ignoriert, RIR/Notiz unverändert, nichts bei unvollständigem Ergebnis, Satzzeit bleibt bei erfasstem Satz) und `WorkoutScreenLink.applySetValues` im Trainingsscreen; ViewModel-Tests
- [x] 4.3 `WatchSessionCoordinator` mit reinen Regeln in `watch_set_values.dart` (Tests in `watch_set_values_test.dart`): `setInput` (Startwerte in Reihenfolge, vier Übungsarten, kg/lbs, `previousText`, Änderungszeit), Änderungszeiten je Satz-ID, `_completeSet` mit Werten nach Prüfung und „Letzte Änderung gilt“, ohne Werte wie bisher; Coordinator-Tests für Akzeptanzkriterien 1–11 und einen Satz mit laufender Eingabe am iPhone

## 5. Abschluss

- [x] 5.1 Gesamtprüfung: `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, betroffene Testdateien, `python3 scripts/check_dart_cognitive_complexity.py`, `python3 scripts/check_ios_sources.py`, `swiftc -parse` für geänderte Swift-Dateien, Testlauf der geteilten Swift-Tests im `swift:6.1`-Container, `openspec validate watch-krone-eingabe --strict`
- Nach dem Merge, außerhalb dieses Changes (braucht Gerät oder Simulator): Bildschirmfotos der Ansichten 1–10 auf 41 und 45 mm mit Standard- und größter Schrift, VoiceOver und abgedunkelt, Vergleich mit der Beschreibung in #832, Rasten-Haptik und Einrasten bei 81,25 kg am Gerät; im PR und im Abschlussbericht als offen ausweisen
