# Tasks

## 1. Native Schnittstelle

- [x] 1.1 Pigeon: `PlatformWorkoutWriteAccess workoutWriteAccess()` und `bool deleteExportedWorkout(String syncIdentifier)` ergänzen, Dart- und Swift-Ausgabe neu erzeugen und formatieren
- [x] 1.2 `NativeHealthKit.swift`: Status lesen ohne Anfrage, Löschen eigener Workouts samt zugeordneter Proben per Sync-Identifier, beim Cardio-Re-Export Proben der ersetzten Version entfernen; `GainerMobilePlatform.swift` leitet weiter
- [x] 1.3 Swift-Test für das Identifier-Format in `RunnerTests.swift`; `swiftc -parse`, `check_ios_sources.py`

## 2. Dart-Daten

- [x] 2.1 Port `HealthWorkoutSyncPlatform` mit `HealthWorkoutWriteAccess`, Umsetzung im Pigeon-Adapter
- [x] 2.2 `LocalSyncStore.readSyncMetadataByPrefix`
- [x] 2.3 `HealthReviewCoordinator`: automatischer Exportpfad ohne Bestätigung und ohne Anfrage, Ledger-Schlüssel, erfolgreichen Ledger-Eintrag bei Fehler erhalten
- [x] 2.4 `CardioHealthExporter`: Inhalts-Hash, Version beim Ersetzen, Export ohne Anfrage, `needsExport`
- [x] 2.5 `HealthWorkoutAutoExportSetting` (Installations-Metadaten, Standard an) und `HealthWorkoutAutoExporter` (Abgleich 35 Tage, Löschen, ein Lauf zur Zeit, Anfrage nur nach dem Beenden)

## 3. Verdrahtung und Oberfläche

- [x] 3.1 `mobile_auth_controller.dart`: Exporter bauen, nach dem ersten Sync aktivieren, nach Syncs mit Änderungen und bei Cardio-Änderungen laufen lassen, beim Schließen entsorgen
- [x] 3.2 Auslöser nach dem Beenden: `ActiveWorkoutController.onWorkoutFinished` aus `WorkoutViewModel.requestFinish`, `CardioSessionController.onSessionFinished` aus `finish`
- [x] 3.3 Schalter „Trainings automatisch sichern“ in `health_review_screen_cupertino.dart`, Übergabe in `mobile_shell.dart`

## 4. Tests und Prüfungen

- [x] 4.1 Unit-Tests des Auto-Exporters für die Akzeptanzkriterien 1–7 mit Fake-Plattform
- [x] 4.2 Bestehende Tests von Coordinator und Cardio-Exporter anpassen und ergänzen (Inhalts-Hash, Ledger bei Fehler)
- [x] 4.3 Widget-Test Schalter; Test für den Auslöser nach dem Beenden
- [x] 4.4 `flutter analyze`, `dart format`, Komplexitätscheck, betroffene Tests, Pigeon-Abgleich
- [x] 4.5 MCP-Hinweise (`GainerMcpGuidance.cs`) und Datenschutztexte prüfen, nur bei falscher Aussage ändern
- [x] 4.6 `graphify update .`

## 5. Review-Nachträge

- [x] 5.1 Health-Schreibtext in `Info.plist` nennt das automatische Sichern samt Änderungen und Löschungen
- [x] 5.2 Cardio-Detail liest den Exportstand bei jeder Meldung des Exporters neu und sperrt Sichern während eines laufenden Exports
- [x] 5.3 Mehr → Apple Health erklärt verweigerten Workout-Schreibzugriff statt eine Nachfrage anzukündigen
- [x] 5.4 Nach dem Beenden auch fragen, wenn nur Puls, Distanz oder Energie unbestimmt sind (`workoutSyncAuthorizationPending`)
- [x] 5.5 App-Review-Hinweise in `deploy/RUNBOOK.md` nennen die Anfrage nach dem Beenden
- [x] 5.6 Automatische Läufe sichern Cardio erst, wenn keine Proben-Rechte mehr offen sind (Wettlauf zwischen Änderungssignal und Dialog)
- [x] 5.7 Cardio-Detail zeigt eine geänderte, noch nicht oder erfolglos neu exportierte Einheit nicht als gesichert; ein Fehler behält Kennung und Version des früheren Exports (`lastAttemptFailed`). Prüfung: `cardio_repository_test.dart` „a changed session is not saved until its new export succeeds…“
- [x] 5.8 Mehr → Apple Health nennt offene Puls-, Distanz- und Energie-Rechte bei erlaubtem Workout. Prüfung: `health_workout_auto_export_toggle_test.dart` „allowed workouts with open heart-rate rights say cardio waits…“
- [x] 5.9 Cardio-Detail liest den Exportstand nach eigener Bearbeitung neu, auch ohne automatischen Lauf (Schalter aus, Einheit älter als 35 Tage). Prüfung: `cardio_detail_screen_test.dart` „nach einer Änderung ist die Einheit erst nach neuem Sichern wieder gesichert“.
- [x] 5.10 Ersetzte Cardio-Proben wiederholbar entfernen: eigener Metadaten-Schlüssel auf Proben, Aufräumen bei jedem Export (auch `alreadyPresent`), Fehler statt stillem Weitermachen, Wiederholung nach `lastAttemptFailed`. Prüfung: XCTest `testCardioSamplesCarryGainersOwnKeyAndOnlyOtherVersionsAreStale`, `cardio_repository_test.dart` „a failed attempt with unchanged contents is retried…“
- [x] 5.11 Gelöschte Cardio-Einheit nach gescheitertem Export trotzdem aus Apple Health entfernen: Fehler-Ledger mit abgeleiteter Kennung (`CardioHealthExporter.stableSyncIdentifier`, gleich `stableCardioSyncIdentifier`), `failed` mit Kennung ist Löschkandidat (`mayBeInHealth`), `deleteExportedWorkout` löscht bei Cardio auch Gainer-Proben ohne Workout. Prüfung: `health_workout_auto_exporter_test.dart` „a cardio session whose export failed is still deleted…“, `cardio_repository_test.dart` „the derived sync identifier matches the native one“, XCTest `testCardioSamplesCarryGainersOwnKeyAndOnlyOtherVersionsAreStale`
- [x] 5.12 Nach einem Fehlversuch nie mit dessen oder niedrigerer Version und anderen Inhalten exportieren (`attemptedSyncVersion`, `attemptedContentHash`). Prüfung: `cardio_repository_test.dart` „a change reverted after a failed attempt is exported above the attempted version“
- [x] 5.13 Ein erneuter Versuch mit unveränderten Inhalten geht nie unter eine früher versuchte oder exportierte Version (Gitar r4851092737). Prüfung: `cardio_repository_test.dart` „a retry with unchanged contents never falls below an earlier attempted version“.
