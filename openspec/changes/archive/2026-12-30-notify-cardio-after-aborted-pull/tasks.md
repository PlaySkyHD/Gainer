# Tasks

- [x] 1.1 Tests in `mobile_auth_controller_test.dart`: abgebrochener Pull, vollständiger Sync mit und ohne neue Seite, „Serverstand übernehmen“ und Bereinigung eines Gerätewechsels melden je genau einmal; ohne den Fix rot. `completeHandover` deckt die Gruppe „meldet übernommene Serverdaten“ in `sync_repository_test.dart` ab.
- [x] 1.2 Meldung in `sync.onServerStateApplied` aufnehmen und in `_synchronizeAndRefresh` streichen. Prüfung: Tests aus 1.1, `sync_repository_test.dart` und `health_workout_auto_exporter_test.dart` grün, `flutter analyze` sauber.
