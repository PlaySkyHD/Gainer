# Tasks

## 1. Fixture

- [x] 1.1 `contracts/fixtures/training-analysis.json`: Fall `wochenwerte-rundungsgrenze` ergänzen und den Regeltext auf „Summe × 7 / Tage“ ändern; bestehende Fälle bleiben gleich. Prüfung: `TrainingAnalysisFixtureTests` ist ohne den Fix nur in diesem Fall rot (65,62 und 6,12).

## 2. Berechnung

- [x] 2.1 `TrainingAnalysis.cs`: Volumen und Arbeitssätze je Woche als Summe × 7 / Tage rechnen. Prüfung: `dotnet test tests/Gainer.UnitTests --filter TrainingAnalysisFixtureTests` ist grün, `git grep "days / 7m" -- src` hat keinen Treffer.
- [x] 2.2 `training_analysis.dart`: denselben Rechenweg verwenden. Prüfung: `training_analysis_fixture_test.dart` ist grün.

## 3. Vergleich beider Seiten

- [x] 3.1 Dieselben erzeugten Eingaben mit festem Seed durch die echten Funktionen beider Seiten schicken: Tageszahlen der drei Zeiträume, Summen genau auf der Rundungsgrenze und ihre Nachbarn. Prüfung: keine Abweichung zwischen App, Server und dem als Bruch gerechneten Soll; das Skript bleibt temporär.
