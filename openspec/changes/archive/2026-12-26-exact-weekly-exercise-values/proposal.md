# Proposal

## Why

App und Server nennen für dieselbe Übung selten ein um 0,01 abweichendes Wochenvolumen oder eine abweichende Zahl der Arbeitssätze je Woche (Issue #1204). Analyse in der App und Antwort des Assistenten widersprechen sich dann. Der Server teilt durch den schon gekürzten Quotienten Tage / 7 und fällt auf der Rundungsgrenze knapp darunter: 225 kg in 24 Tagen sind genau 65,625 kg je Woche, er nennt 65,62 statt 65,63.

## What Changes

- App und Server rechnen Volumen und Arbeitssätze je Woche einer Übung als Summe × 7 / Tage und runden erst das Ergebnis.
- Die Fixture der Trainingsanalyse bekommt einen Fall genau auf der Rundungsgrenze und nennt den neuen Rechenweg.

Non-Goals: der Durchschnitt der Trainings je Woche im Verlauf, Rundungsstellen und Rundungshilfen, eine neue Algorithmusversion. Keine Breaking Changes: HTTP-Verträge, Datenmodelle, MCP-Tools und ihre Felder bleiben gleich; nur die letzte gerundete Stelle zweier Anzeigewerte kann sich ändern. Keine Security-Auswirkungen und keine geänderte Datenverarbeitung. Zuordnung: private Kernjourney (Training).

## Capabilities

### New Capabilities

### Modified Capabilities

- `training-statistics`: neue Anforderung „Wochenwerte einer Übung“.

## Impact

`src/Gainer.Core/Insights/TrainingAnalysis.cs`, `apps/mobile/lib/domain/models/training/training_analysis.dart`, `contracts/fixtures/training-analysis.json`. Leser ohne Codeänderung: MCP-Tools der Trainingsanalyse und des Übungskontexts, Analyse in der App. Tests: `TrainingAnalysisFixtureTests`, `training_analysis_fixture_test.dart`.
