# Tasks

## 1. Server: Modell, Validierung, Sync

- [x] 1.1 `Workout` um `SampleIntervalSeconds`, `HeartRateBpm`, `HeartRateSensorName` und `WorkoutSet` um `CompletedAtUtc` erweitern, EF-Konfiguration mit CHECK und `integer[]`, Migration erzeugen und formatieren; belegt durch `dotnet build` und den Migrations-Snapshot.
- [x] 1.2 `WorkoutValues`/`WorkoutSnapshot` um `HeartRate` (null = behalten) und `WorkoutSetValues.CompletedAtUtc` erweitern, Validierung wie Cardio, Handler und Snapshot-Mapping; Integrationstests für Speichern, Behalten bei `heartRate: null`, Ablehnen ungültiger Reihen und Nutzerisolation.
- [x] 1.3 Protokoll 14 (`SyncProtocol`, `SyncResourceProtocol`, `Workout` Minimum 14; 13 hat #828 belegt) mit `SyncContractTests` und einem Test für `upgrade_required` einer App mit Protokoll 13; OpenAPI neu erzeugen.
- [x] 1.4 `WorkoutHeartRate` in Core (Ø/Max, Satzwerte, Notiz, Übungsmittel, Ø-Erholung) und die Fixture `contracts/fixtures/workout-heart-rate.json` mit den Fällen aus dem Issue; Unit-Test gegen die Fixture.

## 2. MCP

- [x] 2.1 `get_workout` liefert Pulsfelder des Trainings und je Satz, Beschreibung nennt Fenster; Tests mit zwei Nutzern.
- [x] 2.2 `get_workout_summary` liefert Ø/Max und Mittelwerte je Übung; Test.
- [x] 2.3 `log_workout`, `update_workout`, `delete_workout` auf Protokoll 14; `update_workout` behält Reihe und Satzzeiten behaltener Sätze; Tests inkl. Schreibgerät mit Protokoll 13.
- [x] 2.4 Skills `fitness-data-principles` und `training-progression-recovery` ergänzen; Skill-Tests grün.

## 3. App: Domain und Sync

- [x] 3.1 `Workout.heartRate` (`WorkoutHeartRate`-Wert) und `LoggedSet.completedAtUtc` mit JSON, `copyWith`, Gleichheit; Codec und Klemmung; Modell- und Codec-Tests.
- [x] 3.2 `nativeSyncProtocolVersion` 14 mit Protokolltests.
- [x] 3.3 Analysefunktionen in der Domain gegen dieselbe Fixture; Test.
- [x] 3.4 Satzzeit als Domänenfunktion, zentral in `WorkoutViewModel.edit()` angewandt; Tests für iPhone, Uhr, Zurücknehmen und beendetes Training.

## 4. App: Aufzeichnung

- [x] 4.1 Gemeinsamer `HeartRateBuckets`-Kern, `CardioBucketer` darauf umgestellt; bestehende Cardio-Tests grün, neue Tests für den Kern.
- [x] 4.2 Schalter in `CardioPreferences` unter eigenem Metadaten-Schlüssel (Standard an; `CardioPreferenceValues` wächst nicht) und Cardio-Einstellungen mit Fußtext; Tests für Standard, Speichern und Anzeige.
- [x] 4.3 `WorkoutHeartRateRecorder` mit Entwurf in den Sync-Metadaten, Fabrik im `ActiveWorkoutController`, Beenden mit Reihe in `finishWorkout`, Verwerfen, Fortsetzen, Schalterwechsel und gleichzeitige Cardio-Einheit; Tests mit Fake-Plattform.
- [x] 4.4 Live-Anzeige über `connectionState`, beim Gurt zusätzlich höchstens 10 s alter Wert; Widget-Tests.

## 5. App: Auswertung

- [x] 5.1 `WorkoutHeartRateChart` auf dem `CardioChartPainter` mit Satzmarken und Übungsbalken; `CardioHeartRateChart` und Cardio-Goldens unverändert.
- [x] 5.2 Abschnitt „Puls“, Kurzzeile je Übung und Pulsangabe je Satz im beendeten Training, VoiceOver-Texte; Widget-Tests bei Textgröße 1,0, 1,3 und 2,0 und Golden.

## 6. Apple Health

- [x] 6.1 Pigeon `PlatformCompletedWorkoutExport` mit Pulsreihe, Dart und Swift neu generiert, Export im `HealthReviewCoordinator` mit Reihe; Dart-Tests.
- [x] 6.2 `exportCompletedWorkout` mit Pulsproben, gemeinsamem Aufräumen und `watchSamplesExist`; `deleteExportedWorkout` räumt Workout-Proben auf; XCTests für Herkunftsprüfung; Syntax und Build belegt die macOS-CI (auf `clserver` gibt es kein `swiftc`).
- [x] 6.3 Automatischer Export wartet bei Trainings mit Reihe auf die gemeinsame Anfrage; Test.

## 7. Abschluss

- [x] 7.1 Datenschutzerklärung in `deploy/Caddyfile` angepasst.
- [x] 7.2 Lokale Prüfungen: betroffene `dotnet test`-Filter, `flutter analyze`, betroffene Flutter-Tests, `dart format`, Komplexitätscheck, `graphify update .`.

## Workflow follow-up

- openspec-verify-change, gainer-review, Archiv und `openspec validate --specs --strict`, code-review (nur Claude), PR.
- Nachweis nach Merge (TestFlight) gehört zum Deployment und bleibt dem Orchestrator.
