# Tasks

## 1. Vertrag und Health-Typen (Swift, geteilt)

- [x] 1.1 `GainerWatchMessage` um `activeEnergyKcal`, `distanceMeters` und `metricsAtMs` (Schema 1) mit Fabrik für einen Stand und `validMetrics(for:)` (Session-ID, endlich, ≥ 0, ≤ 20 000 kcal bzw. ≤ 1 000 km, je Wert) erweitern; XCTest in `WatchTests` für Rundreise, alte Nachricht ohne Felder, unbekannte Felder, fremde Session, negative und zu große Werte; Prüfung `swiftc -parse` lokal, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“
- [x] 1.2 `GainerHealthTypes.watchRead` um aktive Energie, Geh-/Laufdistanz und Raddistanz erweitern, `GainerWatch/Info.plist` (`NSHealthShareUsageDescription`) anpassen; XCTest `WatchHealthTypesTests` auf die vier Typen und Teilmenge von `phoneRead`; CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“

## 2. Watch-App

- [x] 2.1 `WatchWorkoutManager` liest Summen aus `statistics(for:)`, hält den Basisstand je Session-ID, drosselt auf 5 s, sendet beim Ende der Sitzung einen letzten Stand und liefert den Stand für Befehle; `WatchPhoneLink` hängt ihn an jeden Befehl; Prüfung `swiftc -parse` und zeilenweises Review, CI-Jobs „iOS Simulator build“ (Watch-Target baut)

## 3. iPhone nativ und Pigeon

- [x] 3.1 `NativeWatchConnectivity.receive` verarbeitet Messwerte vor Puls und Befehl, nur für die laufende Einheit (`cardio`/`strength`), und gibt sie an `NativeHeartRateMonitor.receiveWatchMetrics`; der Monitor hält je Session den jüngsten Stand; XCTest für Annahme, fremde Session, älteren Stand und Status-Felder; CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“
- [x] 3.2 `PlatformHeartRateStatus` in `pigeons/mobile_platform_api.dart` um die vier Uhrfelder erweitern, Pigeon neu erzeugen und formatieren, `HeartRateStatus` und Adapter um `WatchMetricsReading` erweitern; Prüfung `dart format --set-exit-if-changed`, `flutter analyze`, Adapter-Test

## 4. Zählregel (Dart)

- [x] 4.1 `WatchMetrics` mit `count` (Zuwächse, fallende Summe, veraltete Stände, Anteil aktiver Zeit), JSON und gerundeten Werten für das Speichern anlegen; Unit-Tests mit den Spec-Szenarien (Pause 600–900 s ergibt 120 kcal, Pausenbeginn zwischen Ständen 85 kcal, Neustart 150 kcal, JSON-Rundreise 140 kcal, Distanz 0 m)
- [x] 4.2 `CardioDraft` um `watchMetrics` (JSON) und `activeShare(from, to)` aus abgeschlossenen und offener Pause erweitern; Unit-Tests für Anteile und alten Entwurf ohne Feld

## 5. Cardio

- [x] 5.1 `CardioSessionController` zählt Stände der eigenen Session im Poll, sichert sie mit dem Entwurf und speichert beim Beenden Methode `watch` mit gerundeter Energie und die Uhrdistanz über `_measuredDistanceKm`; Controller-Tests (Speichern 212 kcal/3,421 km, Rudern ohne Distanz, fremde Session, Ende ohne neuen Stand, Neustart aus dem Entwurf, ohne Uhrwerte unverändert)
- [x] 5.2 Live-Ansicht: Abschnitt „Energie“/„Distanz“ mit Fußnote und Semantik statt Pulsschätzung, sobald Uhrenergie vorliegt; Widget-Tests (mit/ohne Distanz, Pause hält Wert, ohne Uhr wie bisher, VoiceOver) und Textgröße 1,0/1,3/1,5/2,0 ohne Überlauf, Golden `cardio_live_watch_light`

## 6. Krafttraining

- [x] 6.1 `WorkoutWatchEnergyRecorder` mit Metadaten-Speicher `workout-watch-metrics`, Fabrik und Einbau in `ActiveWorkoutController` (Laden, Abfrage alle 5 s im Vordergrund, Sichern, Ende, Abmelden, Fortsetzen ab gespeicherter Uhrenergie, Beginn gesichert in `resumeWorkout`) und Verdrahtung im Konto; Unit-Tests (Zählen, Neustart, fremde Session, Ende verwirft, unabhängig vom Pulsschalter, Fortsetzen ohne erneute Zählung des letzten Stands vor dem Ende, weitergeführte Uhrsitzung, App-Neustart nach dem Fortsetzen, fehlender gesicherter Beginn, Schätzung bleibt nach dem Fortsetzen, ohne Energie übernimmt die Uhr)
- [x] 6.2 `TrainingLogRepository.finishWorkout(watchEnergy:)` und `WorkoutViewModel.requestFinish` übernehmen die Uhrenergie außer bei `manual`; Repository- und View-Model-Tests (240 kcal `watch`, `manual` bleibt, ohne Uhr `met` wie bisher)
- [x] 6.3 Trainingskopf „♥ N bpm · M kcal“ bzw. „M kcal“ mit VoiceOver; Widget-Tests (Uhr, Uhr getrennt, Gurt unverändert) und Textgröße 1,0/1,3/2,0 ohne Überlauf

## 7. Datenschutz und Abschluss

- [x] 7.1 `deploy/Caddyfile` Abschnitt „Apple Watch“: Puls, aktive Energie und je nach Sportart Distanz; watchOS legt die Werte während der Sitzung in Apple Health ab; Prüfung durch Lesen des gerenderten Abschnitts im Diff
- [x] 7.2 Gesamtprüfung: `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, betroffene Testdateien, `python3 scripts/check_dart_cognitive_complexity.py`, `python3 scripts/check_ios_sources.py`, `swiftc -parse` für geänderte Swift-Dateien, `openspec validate watch-energie-distanz --strict`

## Workflow follow-up

- Nach Abgleich: Umsetzung committen, Change archivieren, `openspec validate --specs --strict`, Archiv-Commit.
- Goldens auf x86-64-Linux erzeugen bzw. über `goldens.yml` prüfen.
- Nachweis nach Merge laut Issue (TestFlight, Laufband, Indoor-Rad, Krafttraining mit Uhr).
