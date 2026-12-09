# Tasks

## 1. Domäne und gemeinsame Fixtures

- [x] 1.1 `contracts/fixtures/cardio-analysis.json` um `pauses` und Fälle mit Pause (Puls in der Pause, Phasen nach Pause) erweitern; Dart `CardioAnalysis` und C# `CardioAnalysis` gleichziehen. Prüfung: `cardio_analysis_fixture_test.dart` und `CardioAnalysisFixtureTests` grün.
- [x] 1.2 `week-review.json`, `training-heatmap.json` und `activity-suggestions.json`: Regel auf aktive Dauer, je ein Pausenfall; App- und Server-Implementierungen anpassen. Prüfung: Fixture-Tests in App und Server grün.

## 2. Backend

- [x] 2.1 `CardioPauseValues`, `CardioSessionValues.Pauses`, Entity-Spalte (jsonb) und EF-Migration; null behält gespeicherte Pausen, leere Liste löscht. Prüfung: Integrationstests (alte App ohne `pauses`, Update ohne `pauses` behält Pausen).
- [x] 2.2 Validierung der Pausen (Reihenfolge, Überlappung, Grenzen, höchstens 200, aktive Dauer > 0) mit `validation_failed`. Prüfung: Unit-Tests in `CardioSessionValidation`-Tests.
- [x] 2.3 MCP: `list_cardio_sessions` mit aktiver `DurationMinutes` und `PausedMinutes`, `get_cardio_session` mit aktiver `ActiveDurationSeconds`, `PausedSeconds`, `Pauses`; Beschreibungen „aktive Zeit ohne Pausen“; MCP-Skill `fitness-data-principles` ergänzt. Prüfung: MCP-Integrationstests mit zwei Nutzern.

## 3. App-Daten

- [x] 3.1 `CardioPause`, `CardioSession.pauses` und aktive `duration`, Sync-Codec und lokales Speichern. Prüfung: `cardio_sync_codec_test.dart` und Modelltests.
- [x] 3.2 Alle Nutzer der Dauer (Tagebuch, Kalender, Detail, Heatmap, Wochenstatistik, Wochenrückschau, Fortschritt, Aktivitätsvorschläge) auf aktive Dauer umstellen. Prüfung: bestehende und Fixture-Tests grün, Test mit Pausenfall.

## 4. Controller und Entwurf

- [x] 4.1 `CardioDraft` mit `pauses` und `pausedAtUtc` samt JSON-Roundtrip; `CardioBucketer` markiert keine RR in der Pause. Prüfung: Modelltests.
- [x] 4.2 `pause()`/`resume()` im Controller, `elapsed` aktiv, Persistenz und Wiederherstellung, Beenden in der Pause (Ende = Pausenbeginn, keine Erholung), Kurz-Check aktiv, serialisiert. Prüfung: `cardio_session_controller_pause_test.dart` mit injizierter Uhr.

## 5. Pigeon und Nativ

- [x] 5.1 `PlatformCardioMonitoringConfig` mit `pausedSeconds` und `pausedAtUtcEpochMilliseconds`, Generierung, Übergabe aus dem Controller. Prüfung: Dart-Test der Konfiguration.
- [x] 5.2 `CardioZoneAlarm` (Stille in der Pause, Karenz nach Fortsetzen, Aufwärmen/Phasen aktiv), `CardioVoiceSchedule` (aktive Minuten, „Pausiert.“/„Weiter.“), Live-Activity-`ContentState` (`timerStart`, `pausedElapsedSeconds`) und Widget. Prüfung: `RunnerTests/CardioTests.swift` in der PR-CI (iOS-Job).

## 6. Watch

- [x] 6.1 `GainerWatchState` mit `pausedAtMs`/`pausedSeconds`, Befehle `pause`/`resume`, `watch_session_coordinator.dart` (Zustand und Befehle mit Session-Prüfung). Prüfung: `watch_session_coordinator_test.dart`.
- [x] 6.2 `WatchCardioView` mit „Pausiert“, Pause/Fortsetzen über „Beenden“, deaktiviert ohne iPhone. Prüfung: `WatchTests.swift` in der PR-CI (Watch-Job).

## 7. UI

- [x] 7.1 Live-Ansicht mit „Pause“/„Fortsetzen“, Hinweis „Pausiert · seit m:ss“, stehender Dauer, Haptik und VoiceOver; laufende Karte „Cardio pausiert“. Prüfung: `cardio_live_pause_test.dart` (laufend, pausiert, Beenden in der Pause, Textgröße 1,3 und 2, laufende Karte) und Golden `cardio_live_paused_light`.
- [x] 7.2 Detailansicht mit Zeile „Pausen“ und Pulskurve mit grauem Pausenband und gestricheltem Puls. Prüfung: `cardio_live_pause_test.dart` (Detail mit und ohne Pause) und Golden `cardio_detail_paused_light`.

## 8. Apple Health

- [x] 8.1 Export mit `.pause`/`.resume`-Events und aktiver Dauer; Pausen im Ledger-Hash. Prüfung: `health_workout_auto_exporter_test.dart`/Exporter-Test für den Hash, native Umsetzung über die PR-CI.

## 9. Abschluss

- [x] 9.1 `dotnet test` der betroffenen Projekte, `flutter analyze`, `flutter test` der betroffenen Ordner, `dart format`, `scripts/check_dart_cognitive_complexity.py`. Prüfung: alle grün.
