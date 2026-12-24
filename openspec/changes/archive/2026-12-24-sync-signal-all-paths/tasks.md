# Tasks

## 1. Signal

- [x] 1.1 Tests in `apps/mobile/test/data/services/mobile_auth_controller_test.dart`: `SyncViewModel.forceLocalStates` übernimmt eine Mahlzeit von heute, einmal vollständig und einmal mit Abbruch nach der ersten Seite → Widget-Stand mit 450 kcal und neu geplante Erinnerungen (vor dem Fix rot).
- [x] 1.2 Tests in `apps/mobile/test/data/sync/sync_repository_test.dart`: Lauf, „Serverstand nutzen“ und Gerätewechsel melden sich je einmal, auch nach einem Fehler.
- [x] 1.3 `onServerStateApplied` in `SyncRepository` und Anschluss in `AccountScope`. Prüfung: Tests aus 1.1 und 1.2 grün.

## 2. Prüfungen

- [x] 2.1 `flutter analyze`, `dart format`, Tests laut `scripts/affected_flutter_tests.py`, `scripts/check_dart_cognitive_complexity.py` und `openspec validate sync-signal-all-paths --strict` grün.
