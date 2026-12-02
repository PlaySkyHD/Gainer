## Why

In PR #536 war das Sonar-Gate rot: Die Abdeckung des neuen Codes lag bei 75 % statt 80 %. Einzige nicht abgedeckte Zeile war ein Callback `WithArgs(context => …)` in `src/Gainer.AppHost/Program.cs`. `AppHostTopologyTests` baut nur das Ressourcenmodell und führt Argument- und Umgebungs-Callbacks nie aus. Lokal gibt es keine Coverage-Messung, deshalb kostete das eine zusätzliche Runde aus Fix, CI, Sonar und Review (#537).

## What Changes

- Die Backend-Instructions ergänzen im Punkt zum Sonar-Gate die AppHost-Falle: Callbacks in `WithArgs`/`WithEnvironment` zählen als nie ausgeführte Zeilen; Werte direkt an `WithArgs(params object[])` bzw. `WithEnvironment(name, value)` übergeben.

Non-Goals: Änderungen an AppHost-Code, Tests oder Sonar-Konfiguration.

## Capabilities

### Modified Capabilities
- agent-workflows: Backend-Instructions nennen Callbacks im AppHost als Coverage-Falle des Sonar-Gates.
