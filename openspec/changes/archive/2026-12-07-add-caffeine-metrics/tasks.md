# Tasks

## 1. Fixture

- [x] 1.1 `contracts/fixtures/caffeine-metrics.json` mit Regeln, Rechenbeispiel aus #753 und Randfällen (Periode vor erstem Koffein-Tag, in der Zukunft, Y = 0, N = 0, Schlafenszeit nach Mitternacht am letzten Periodentag, Gleichstand Toleranz, Geplantes nach jetzt); Prüfung: Fixture-Tests 2.2 und 4.2.

## 2. App-Domain (Dart)

- [x] 2.1 `lib/domain/models/nutrition/caffeine_metrics.dart`: `CaffeineMetrics.compute(timeline, start, end, firstCaffeineDay)` mit Integral, Nächten, Tagen nie bei 0 mg und Ø Tagessumme.
- [x] 2.2 `test/domain/nutrition/caffeine_metrics_fixture_test.dart`; Prüfung: `flutter test test/domain/nutrition` grün.

## 3. App (ViewModel, UI)

- [x] 3.1 `CaffeineHistoryViewModel.metrics`: Kennzahlen für die eingerastete Woche/Monat aus geladenen Blöcken und frühestem Koffein-Tag; Prüfung über die Widget-Tests in 3.2.
- [x] 3.2 Gruppe „Kennzahlen“ im Sheet (Periodentitel, vier Zeilen, Fußnote, Semantik „Durchschnittlicher …“, Zeilen bei Y = 0 ausgeblendet, „Kein Koffein“); Widget-Tests in `test/ui/nutrition/caffeine_history_test.dart` (dort liegen Repository mit Uhr und Zoom-Helfer aus #752) für AK 2–7 inkl. Textgrößen 1,3/1,5/2,0.
- [x] 3.3 Golden Woche mit Kennzahlen in `test/ui/nutrition/nutrition_caffeine_golden_test.dart` (fester Mittag); lokal `flutter test --tags golden` ohne Laufzeitfehler, Referenzen aus `goldens.yml`.
- [x] 3.4 `flutter analyze`, `dart format --set-exit-if-changed lib test`, `python3 scripts/check_dart_cognitive_complexity.py`, betroffene Ernährungstests grün.

## 4. Server und MCP

- [x] 4.1 `src/Gainer.Core/Nutrition/CaffeineMetrics.cs` analog zur App.
- [x] 4.2 `tests/Gainer.UnitTests/CaffeineMetricsFixtureTests.cs`; Prüfung: `dotnet test tests/Gainer.UnitTests --filter Caffeine` grün.
- [x] 4.3 `INutritionQueries.GetFirstCaffeineDateAsync` (nur angemeldeter Nutzer), `summary` in `get_caffeine_timeline`, Beschreibung mit Definitionen und Hinweis; Integrationstests in `ConnectorFlowTests.Caffeine.cs` (Werte, null-Fall, Nutzertrennung) grün.
- [x] 4.4 MCP-Skill `fitness-data-principles`: Fragezeile und Regel für die Kennzahlen.

## 5. Abschluss

- [x] 5.1 `openspec validate add-caffeine-metrics --strict` und `graphify update .`.
