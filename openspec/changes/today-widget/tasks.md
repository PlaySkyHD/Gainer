# Tasks

## 1. Tagesstand in Dart

- [ ] 1.1 Reiner Baustein für den Stand (Plan-Texte für 7 Tage, Werte, ausgeblendet). Prüfung: `today_widget_snapshot_test.dart` (Plan-Lagen, Reihenfolge, Zeitumstellung) und Vergleich mit `CalendarViewModel` in `today_widget_publisher_test.dart`.
- [ ] 1.2 `TodayWidgetPublisher` mit Sammelzeit, Hintergrund, Mitternacht, Schalter und Rücknahme bei Fehler. Prüfung: `today_widget_publisher_test.dart`.
- [ ] 1.3 Coordinator bindet den Publisher ein und beendet ihn vor `clear`; Start ohne Konto löscht den Stand. Prüfung: `native_feature_lifecycle_coordinator_test.dart`, `mobile_auth_controller_test.dart`.

## 2. Native Seite

- [ ] 2.1 Vertrag, Tagesauswahl und Texte in `GainerTodaySnapshot.swift`. Prüfung: `TodaySnapshotTests.swift` über `scripts/check_shared_swift.sh` und CI.
- [ ] 2.2 Pigeon-Methode `publishTodaySnapshot` und Store mit Generation und Löschen. Prüfung: `pigeon_native_features_platform_test.dart`, `RunnerTests.swift` in der iOS-CI.
- [ ] 2.3 Widget „Heute“ in vier Größen mit Timeline, Tippzielen, VoiceOver und `privacySensitive`. Prüfung: Build der Extension in der iOS-CI, `scripts/check_ios_sources.py`.
- [ ] 2.4 Privacy-Manifest der Extension mit `1C8F.1`. Prüfung: `privacy_manifest_test.dart`.

## 3. Schalter

- [ ] 3.1 Gruppe „Widgets“ unter „Mehr“ mit Fehlermeldung und Rücksprung; Ausnahme 4 in `backend.instructions.md`. Prüfung: `widgets_more_section_test.dart`, auch Textgröße 2 auf 320 pt.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
- Nachweis nach Merge auf dem Gerät (TestFlight): vier Größen einrichten, Eintrag erfassen, sperren, abmelden.
