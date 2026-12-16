# Tasks

## 1. Regressionstest

- [x] 1.1 In `MuscleSuggestionTests` einen `[TestMethod]` mit `[DataRow]` für `{}`, `{"output":{}}` und `{"output":[{"type":"message"}]}` ergänzen, der `MuscleSuggestionException` mit Code `invalid_provider_response` und Status 502 erwartet; Prüfung: Test läuft vor dem Fix rot (falsche Ausnahme)

## 2. Gemeinsamer Leser

- [x] 2.1 `OpenAiOutputText` nach `src/Gainer.Infrastructure/Ai/OpenAiOutputText.cs` (Namespace `Gainer.Infrastructure.Ai`, `internal`, Inhalt unverändert) verschieben und `using` in `OpenAiMealEstimator` und `OpenAiNutritionLabelScanner` anpassen; Prüfung: Build ohne Warnungen, `MealEstimationTests` und `NutritionLabelScannerTests` grün
- [x] 2.2 In `OpenAiMuscleSuggester.ParseResponse` den Ausgabetext über `OpenAiOutputText.Read` lesen; Prüfung: Test aus 1.1 und übrige `MuscleSuggestionTests` grün, `git grep -n 'GetProperty("output")' -- src` ohne Treffer

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
