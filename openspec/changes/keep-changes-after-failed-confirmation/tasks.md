# Tasks

- [x] 1.1 Tests in `year_review_view_model_test.dart`: „Stimmt so“ und „Rückgängig“ zu einem anderen Satz während einer scheiternden Bestätigung (ohne den Fix rot), Bestätigung während eines laufenden Ladens (ohne das erneute Laden in `_changeConfirmed` rot), kein Neuladen nach einem Fehler ohne überlappende Änderung.
- [x] 1.2 `_missedChange` in `YearReviewViewModel` umsetzen. Prüfung: Tests aus 1.1 und `flutter test test/ui/year_review` grün, `flutter analyze` sauber.
