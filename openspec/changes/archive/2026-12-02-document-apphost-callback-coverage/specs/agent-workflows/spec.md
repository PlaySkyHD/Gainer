## ADDED Requirements

### Requirement: AppHost-Callbacks als Coverage-Falle nennen
Die Backend-Instructions SHALL im Punkt zum Sonar-Gate festhalten, dass `AppHostTopologyTests` keine Callbacks in `src/Gainer.AppHost/Program.cs` ausführt, Lambdas in `WithArgs`/`WithEnvironment` deshalb als nie ausgeführte Zeilen zählen und Werte direkt an `WithArgs(params object[])` bzw. `WithEnvironment(name, value)` zu übergeben sind.

#### Scenario: Neues Argument mit Secret im AppHost
- **GIVEN** ein Agent ergänzt im AppHost ein Container-Argument, das einen geheimen Parameter enthält
- **WHEN** er `src/Gainer.AppHost/Program.cs` bearbeitet und die dafür geladenen Backend-Instructions befolgt
- **THEN** übergibt er einen `ReferenceExpression` direkt an `WithArgs` statt eines Callbacks, und die neue Zeile zählt in Sonar als abgedeckt.
