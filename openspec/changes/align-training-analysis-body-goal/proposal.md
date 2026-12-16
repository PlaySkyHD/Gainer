# Proposal

## Why

Die Trainingsanalyse und der Vorwert im laufenden Training (#897) kennen das aktive Körperziel nicht. Im Cut verlangen sie dasselbe Steigerungstempo wie im Aufbau, werten gehaltene Leistung als Stagnation mit „Reiz wechseln“ und lösen schon bei leichtem Rückgang einen Deload aus. Ein echtes Konto zeigte ohne ein einziges Ermüdungssignal 10 Deloads und 12 Reizwechsel (#959). Halten ist im Defizit die realistische Erwartung (Murphy & Koehler 2022, Helms et al. 2014, Roberts et al. 2020).

## What Changes

- Neue Regelversion `training-analysis-v3`: Die Analyse liest das aktive Körperziel (nicht beendet, `startDate` ≤ `today`). Ohne Ziel und bei `Bulk` gelten die v2-Regeln unverändert.
- Bei `Maintain` und `Cut`: neuer Status `Holding` („Gehalten“, positive Farbe, keine Ursachen) statt `Stagnating`; kein Reizwechsel aus Stagnation; Deload nur bei Ermüdungssignal oder e1RM-Änderung ≤ −10 % (konservative Gainer-Heuristik), sonst neue Empfehlung `Hold` mit eingetragenem Topgewicht und kleinster Topsatz-Wdh.
- Bei `Cut` wird aus „Wiederholungen steigern“ im Bereich die Empfehlung `Hold`; am oberen Ende bleibt „Gewicht erhöhen“ samt Schlafbremse, unter dem Bereich „Gewicht halten“.
- Das Ergebnis nennt das berücksichtigte Ziel (`BodyGoal`); `Hold` trägt Ziel und Grund (im Bereich oder leichter Rückgang).
- App: Badge „Gehalten“, Empfehlungstexte, Hinweiszeile und Platzhalter im laufenden Training für `Hold`; alle drei Aufrufer übergeben die Körperziele.
- Server/MCP: `get_training_analysis` und `get_exercise_context` rechnen mit dem aktiven Ziel aus derselben Transaktion; Tool-Beschreibung und MCP-Skills nennen die neuen Regeln.
- Keine **BREAKING** Änderung: neue Enum-Werte und optionale Felder; ältere App-Versionen rechnen lokal weiter v2.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-statistics`: Status `Holding`, Empfehlung `Hold`, Körperziel in Status und Empfehlung, keine Ursachen bei `Holding`, Version v3, Fixture mit Körperzielen.
- `training-session`: Hinweiszeile und Platzhalter für `Hold`.
- `ai-connector`: `get_training_analysis` mit Version v3, Ziel und den neuen Regeln in der Beschreibung.

## Impact

- Core: `src/Gainer.Core/Insights/TrainingAnalysis.cs`, `AnalysisCauses.cs`, `InsightAlgorithms.cs`.
- Infrastructure: `TrainingAnalysisQueries.cs` liest `BodyGoals` in der bestehenden RepeatableRead-Transaktion.
- Api/MCP: `GainerAnalysisTools.cs` (Beschreibung, Felder `BodyGoal`, `HoldReason`), Skills `fitness-data-principles`, `training-plan-builder`, `training-progression-recovery/references/progression-and-periodization.md`.
- App: `training_analysis.dart`, `training_suggestion.dart`, ViewModels der Trainingsanalyse, der Übungsstatistik und des laufenden Trainings, Screens der Analyse und Übungsstatistik.
- Fixture `contracts/fixtures/training-analysis.json` (Eingabe `bodyGoals`, neue Fälle, v3).
- Kein Datenmodell, keine Migration, kein Sync, keine neue Datenkategorie. Sicherheit: das Ziel wird nur für den angemeldeten Nutzer über den globalen Query-Filter gelesen; keine neuen Endpunkte.
- Non-Goals: Energiebilanz als Signal, eigene Trainingseinstellung, Änderung der Deload-Abrundung, Satz-/RIR-Vorschläge und Deload-Wochen (#890).
- Phase: private Kernjourney (Training).
