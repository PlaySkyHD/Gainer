# Tasks

## 1. Native Schnittstelle

- [ ] 1.1 Pigeon: `PlatformWorkoutWriteAccess workoutWriteAccess()` und `bool deleteExportedWorkout(String syncIdentifier)` ergänzen, Dart- und Swift-Ausgabe neu erzeugen und formatieren
- [ ] 1.2 `NativeHealthKit.swift`: Status lesen ohne Anfrage, Löschen eigener Workouts samt zugeordneter Proben per Sync-Identifier, beim Cardio-Re-Export Proben der ersetzten Version entfernen; `GainerMobilePlatform.swift` leitet weiter
- [ ] 1.3 Swift-Test für das Identifier-Format in `RunnerTests.swift`; `swiftc -parse`, `check_ios_sources.py`

## 2. Dart-Daten

- [ ] 2.1 Port `HealthWorkoutSyncPlatform` mit `HealthWorkoutWriteAccess`, Umsetzung im Pigeon-Adapter
- [ ] 2.2 `LocalSyncStore.readSyncMetadataByPrefix`
- [ ] 2.3 `HealthReviewCoordinator`: automatischer Exportpfad ohne Bestätigung und ohne Anfrage, Ledger-Schlüssel, erfolgreichen Ledger-Eintrag bei Fehler erhalten
- [ ] 2.4 `CardioHealthExporter`: Inhalts-Hash, Version beim Ersetzen, Export ohne Anfrage, `needsExport`
- [ ] 2.5 `HealthWorkoutAutoExportSetting` (Installations-Metadaten, Standard an) und `HealthWorkoutAutoExporter` (Abgleich 35 Tage, Löschen, ein Lauf zur Zeit, Anfrage nur nach dem Beenden)

## 3. Verdrahtung und Oberfläche

- [ ] 3.1 `mobile_auth_controller.dart`: Exporter bauen, nach dem ersten Sync aktivieren, nach Syncs mit Änderungen und bei Cardio-Änderungen laufen lassen, beim Schließen entsorgen
- [ ] 3.2 Auslöser nach dem Beenden: `ActiveWorkoutController.onWorkoutFinished` aus `WorkoutViewModel.requestFinish`, `CardioSessionController.onSessionFinished` aus `finish`
- [ ] 3.3 Schalter „Trainings automatisch sichern“ in `health_review_screen_cupertino.dart`, Übergabe in `mobile_shell.dart`

## 4. Tests und Prüfungen

- [ ] 4.1 Unit-Tests des Auto-Exporters für die Akzeptanzkriterien 1–7 mit Fake-Plattform
- [ ] 4.2 Bestehende Tests von Coordinator und Cardio-Exporter anpassen und ergänzen (Inhalts-Hash, Ledger bei Fehler)
- [ ] 4.3 Widget-Test Schalter; Test für den Auslöser nach dem Beenden
- [ ] 4.4 `flutter analyze`, `dart format`, Komplexitätscheck, betroffene Tests, Pigeon-Abgleich
- [ ] 4.5 MCP-Hinweise (`GainerMcpGuidance.cs`) und Datenschutztexte prüfen, nur bei falscher Aussage ändern
- [ ] 4.6 `graphify update .`
