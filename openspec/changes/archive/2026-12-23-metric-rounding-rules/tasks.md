# Tasks

## 1. Regeln ergänzen

- [x] 1.1 `.agents/instructions/backend.instructions.md`, direkt hinter „Rechnet die App eine Kennzahl selbst, rechnet der Server sie gleich“: Regel zu Kennzahlen aus nicht endlichen Quotienten samt Abgrenzung und Ausnahme für „Vergleich mit dem letzten Mal“. Prüfung: `git grep -n compareStatisticsValues -- .agents/instructions` trifft nur diese Datei; `roundToTwoDecimals` und `compareStatisticsValues` treffen in `apps/mobile/lib`, `static decimal? Percent(` in `src/Gainer.Core/Insights/TrainingAnalysis.cs`.
- [x] 1.2 Direkt dahinter: Regel zum differenziellen Vergleich vor dem ersten Review. Prüfung: `git grep -n "differenziell vergleichen" -- .agents/instructions` trifft nur diese Datei.

## 2. Prüfungen

- [x] 2.1 `scripts/lint.sh` und `openspec validate metric-rounding-rules --strict` grün.
