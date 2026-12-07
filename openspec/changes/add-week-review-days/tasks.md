# Tasks

## 1. Fixture

- [x] 1.1 `contracts/fixtures/week-review.json` auf `week-review-v2` heben, Regel für `days` ergänzen (inkl. zulässiger Rundungsabweichung der Cardiominuten), in jedem Fall erwartete `days` ergänzen und einen Fall mit zwei Trainings an einem Tag, Tag ohne Ziel (`noTarget`), fehlendem Protein bei Proteinziel (`missed`), zwei Cardio-Einheiten an einem Tag anlegen; Prüfung: Fixture-Tests 2.2 und 3.2.

## 2. App (Dart)

- [x] 2.1 `WeekReviewDay`, `WeekReviewTargetStatus` und `days` in `computeWeekReview` aus gemeinsamen Zwischenschritten (Ernährungsstatus je Tag, Trainingseinträge, Schritt-Tagesmaxima, Cardio je Tag); `algorithmVersion` = `week-review-v2`.
- [x] 2.2 `test/domain/insights/week_review_fixture_test.dart` prüft `days` und die Konsistenzregeln; Prüfung: `flutter test --reporter failures-only test/domain/insights` grün (vorher rot gegen die neue Fixture).
- [x] 2.3 `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, `python3 scripts/check_dart_cognitive_complexity.py` und die bestehenden Wochenrückschau-UI-Tests (`grep -rl week_review test`) grün.

## 3. Server (C#)

- [x] 3.1 `WeekReviewDay`, `WeekReviewTargetStatus` und `Days` in `WeekReviewCalculator`; `AlgorithmVersion` = `week-review-v2`.
- [x] 3.2 `WeekReviewFixtureTests` prüft Version, `days` und Konsistenzregeln; Prüfung: `dotnet test tests/Gainer.UnitTests --filter WeekReviewFixtureTests` grün.

## 4. MCP

- [x] 4.1 `WeekReviewResult.Days` (`calories`/`protein` als `hit|missed|noTarget`), Tool-Beschreibung mit Tageswerten und v2, Zeile „How was my week?“ in `Mcp/Skills/fitness-data-principles/SKILL.md`; übrige Skills per `git grep -n -i 'week review\|week_review' -- src/Gainer.Api/Mcp` geprüft.
- [x] 4.2 `ConnectorFlowTests.WeekReview.cs` prüft v2, sieben `days`, `workouts` je Tag, `kilocalories: null` ohne Ernährung und Isolation A/B; Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter AssistantReadsTheLastCompletedWeekOfItsOwnerOnly` grün.

## 5. Abschluss

- [x] 5.1 `openspec validate add-week-review-days --strict` grün und `graphify update .` ausgeführt.
