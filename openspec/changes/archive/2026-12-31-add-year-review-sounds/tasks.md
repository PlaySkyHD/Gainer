# Tasks

- [x] 1.1 Fünf WAV-Dateien unter `assets/sounds/year_review/` samt Erzeugungsskript. Prüfung: erneuter Lauf ergibt dieselben Dateien.
- [x] 1.2 Pigeon-Schnittstelle und `NativeYearReviewSounds` mit Vorrang für Timerton und Ansage. Prüfung: `check_ios_sources.py`, `swiftc -parse`, XCTest im CI-Job für iOS.
- [x] 1.3 Merker für den Ton in `YearReviewSource`. Prüfung: `year_review_source_test.dart`.
- [x] 1.4 `YearReviewEffects`, Momente der Karten und Haptik. Prüfung: `year_review_effects_test.dart`.
- [x] 1.5 Ton-Knopf neben ×. Prüfung: `year_review_effects_test.dart`, `year_review_deck_test.dart` bei Textgröße 2, Goldens.
