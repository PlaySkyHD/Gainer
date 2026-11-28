# Proposal

## Why

Ein KI-Agent (ChatGPT über den MCP-Connector) analysiert das Training des Nutzers. Bisher muss er dafür viele Tools einzeln aufrufen und die Verbindungen selbst herstellen: In welchen Plänen steht eine Übung, wie viel trägt sie zum Volumen ihrer Muskeln bei, welche Übung kommt als Ersatz in Frage, und warum stagniert sie? Statt einer allgemeinen Graph-Schicht kommen drei gezielte verknüpfte Ansichten, jeweils gleichzeitig in App und MCP-Server mit gemeinsamer Fixture.

## What Changes

- Neues MCP-Tool `get_exercise_context(exerciseId oder name, period, sessions)`: Übung mit Haupt- und Hilfsmuskeln und Gerät, Einträge aktiver Pläne mit Aufwärm- und Arbeitssätzen, letzte Einheiten, Analyse der Übung aus der Trainingsanalyse und Anteil der Übung an den Wochensätzen jedes ihrer Muskeln. Reine Berechnung `ExerciseContext` in C# und Dart, Fixture `exercise-context.json`.
- Neues MCP-Tool `get_exercise_alternatives(exerciseId, limit)`: Katalog- und eigene Übungen nach Muskelüberschneidung gerankt (Hauptmuskel stärker gewichtet als Hilfsmuskel, Gerät vermerkt), ohne die Übung selbst und ohne archivierte. Reine Berechnung `ExerciseAlternatives`, Fixture `exercise-alternatives.json`.
- Trainingsanalyse: Die Empfehlung „Reiz wechseln“ nennt bis zu drei Alternativen. Stagnierende und sinkende Übungen bekommen Gründe (`causes`): Wochensätze ihrer Muskeln in der ersten gegen die zweite Zeitraumhälfte, Ermüdung anderer Übungen mit gleichem Hauptmuskel und Gesamtermüdung. `get_training_analysis` liefert beides; die Fixture `training-analysis.json` deckt es ab.
- App: neuer Tab „Kontext“ in der Übungsstatistik (Entwicklung der letzten 3 Monate mit letzten Einheiten, Ursachen, Muskeln, Anteil am Wochenvolumen, Pläne, Alternativen); das Detail der Trainingsanalyse zeigt Ursachen und bei „Reiz wechseln“ die Alternativen.

## Grenzen

- Pläne haben kein Wiederholungsziel. Der Kontext nennt Aufwärm- und Arbeitssätze je Eintrag; den Wiederholungsbereich liefert die Empfehlung.
- Ein Plan ist in Gainer ein Trainingstag; Tage im Trainingsrhythmus liefert weiterhin `get_training_schedule`.
- Die Gründe sind Hinweise aus geloggten Daten, keine Ursachenanalyse und keine medizinische Beratung.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-statistics`: neue Anforderungen für Übungskontext, Alternativen und Ursachen; „Gleiche Kennzahlen in App und Server“ umfasst die neuen Fixtures.
- `ai-connector`: neue Anforderung für `get_exercise_context` und `get_exercise_alternatives`; „Trainingsanalyse über MCP“ umfasst Gründe und Alternativen.

## Impact

`Gainer.Core/Insights` (`ExerciseAlternatives`, `ExerciseContext`, `AnalysisCauses`, `TrainingAnalysis.Compute` mit optionalem Katalog, `ITrainingAnalysisQueries`), `Gainer.Infrastructure/Persistence/TrainingAnalysisQueries`, `Gainer.Api/Mcp` (`GainerExerciseTools`, `GainerAnalysisTools`, Registrierung), App (`exercise_alternatives.dart`, `exercise_context.dart`, `training_analysis.dart`, Übungsstatistik und Trainingsanalyse), Fixtures, Tests in `Gainer.UnitTests`, `Gainer.IntegrationTests` und `apps/mobile/test`. Keine Migration, kein Sync, keine HTTP-Verträge.
