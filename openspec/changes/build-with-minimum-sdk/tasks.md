# Tasks

## 1. Build mit der Untergrenze

- [x] 1.1 Die neun Initialisierungen in `tests/Gainer.IntegrationTests/NutritionApiControllerTests.cs` als Sammlungsinitialisierer schreiben. Prüfung: `dotnet build Gainer.slnx --no-incremental` endet mit SDK 10.0.103 ohne Warnung und Fehler, `dotnet format Gainer.slnx --verify-no-changes --severity info --no-restore` endet mit Exit 0, und der CI-Job „Backend build and test“ führt die 7 Tests der Klasse aus.
- [x] 1.2 Den Satz zu Befunden eines älteren SDK in `.agents/instructions/backend.instructions.md` an den Punkt „Analyzer“ anfügen. Prüfung: `git grep -n 'EnforceCodeStyleInBuild' -- .agents` liefert genau einen Treffer in dieser Datei.

## 2. Abschluss

- [x] 2.1 SDK-Auswahl und Regeln bleiben unverändert. Prüfung: `git diff --exit-code origin/main -- global.json .editorconfig Directory.Build.props` endet mit Exit 0.
- [x] 2.2 `tools/openspec/openspec.sh validate build-with-minimum-sdk --strict` meldet keinen Befund.
