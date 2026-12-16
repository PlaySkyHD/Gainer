# Design

## Context

Die Trainingsanalyse rechnet in App (`training_analysis.dart`) und Server (`TrainingAnalysis.cs`) nach denselben Regeln, festgehalten in `contracts/fixtures/training-analysis.json`. Das Körperziel liegt in der App in `BodyRepository.read()` und auf dem Server in `context.BodyGoals`; Wochenrückschau und Ernährungsziele lesen es schon. Fachliche Regeln, Texte und Grenzen sind im Issue #959 mit Nutzerentscheidungen vom 2026-12-12 festgelegt.

## Goals / Non-Goals

**Goals:** Status und Empfehlung je aktivem Körperziel (Regeln 1–7 aus #959), identisch in App und Server, über MCP sichtbar, Version `training-analysis-v3`.

**Non-Goals:** Energiebilanz als Signal, eigene Trainingseinstellung, Deload-Abrundung, Satz-/RIR-Vorschläge (#890).

## Decisions

- **Neue Enum-Werte** `Holding` (Status) und `Hold` (Empfehlung) statt Umdeutung bestehender Werte. Ältere Clients sehen über MCP unbekannte Werte nur als Text; die App rechnet lokal.
- **Grund des Haltens** als Enum `HoldReason` (`InRange`, `SlightDecline`) an der Empfehlung, zusammen mit `BodyGoal`. Der Text unterscheidet beide Fälle; ohne eigenes Feld müsste ihn der Status oder ein fehlender Bereich verschlüsseln. Bei anderen Empfehlungen sind beide Felder null.
- **Zielauflösung gemeinsam:** Core `TrainingAnalysis.ActiveBodyGoal(goals, today)` und Dart `activeBodyGoalKind(goals, today)` wählen unter den nicht beendeten Zielen mit `startDate` ≤ `today` das mit dem spätesten Starttag. Die Fixture übergibt die Ziele als Liste (`bodyGoals`: `kind`, `startDate`, `endedAtUtc`) und prüft so die Auflösung mit.
- **Parameterbündel im Core:** `Compute` hat schon sieben Parameter (S107). Der optionale Katalog und das Ziel kommen als `TrainingAnalysisOptions(Catalog, BodyGoal)`; die drei Aufrufer (Queries, zwei Tests) ziehen nach.
- **Parameterbündel in der App:** Dort gilt S107 ebenso. `compute` bekommt Katalogindex und Körperziele als `TrainingAnalysisOptions`; `TrainingRecommendation` trägt Ziel und Grund als Record `hold` und den Wiederholungsbereich als Record `range`, die bisherigen Getter `repetitionRangeLow`/`High` bleiben.
- **Regelort:** Status wird nach v2 bestimmt und bei Erhalt/Cut aus `Stagnating` zu `Holding`. Die Empfehlung prüft nacheinander Ermüdung, `Regressing` (mit −10-%-Grenze bei Erhalt/Cut), Reizwechsel nur bei `Stagnating`, dann doppelte Progression, in der im Cut `IncreaseReps` zu `Hold` wird. Die Schlafbremse wirkt weiter nur auf `IncreaseWeight`.
- **Ursachen:** `AnalysisCauses` und `analysisCausesOf` liefern nur für `Stagnating` und `Regressing` Gründe; `Holding` fällt damit automatisch heraus. Die UI-Bedingungen „Mögliche Ursachen“ prüfen dieselben zwei Status.
- **Server-Lesen:** `TrainingAnalysisQueries.AnalysisInputsAsync` liest die Ziele (Art, Starttag, Endzeitpunkt) in derselben RepeatableRead-Transaktion; der globale Query-Filter isoliert die Nutzer.
- **App-Aufrufer:** Trainingsanalyse, Übungsstatistik und laufendes Training lesen die Ziele über `BodyRepository` und übergeben sie an `compute`.
- **Badge-Farbe** `colors.accent` wie „Steigt“; neuer Text in bestehender Komponente, kein neues Layout. Der Tab „Kontext“ zeigt den Status schon heute als Wert der Zeile „Status“ ohne Badge; das bleibt so, „Gehalten“ erscheint dort als Wert.

## Risks / Trade-offs

- Gewollter Versatz: Im Cut schlägt die Analyse nie selbst +1 Wdh. vor; ein langsamer Rückgang zwischen 2,5 und 10 % ergibt dauerhaft „Halten“. Sinkende Wiederholungen fängt weiter `DecliningRepetitions` ab.
- Die −10-%-Schwelle ist eine Heuristik, keine Studienschwelle; die MCP-Beschreibung sagt das.
- Goldens: Neue Texte erscheinen nur bei aktivem Ziel; bestehende Goldens haben kein Ziel und bleiben gleich.

## Migration Plan

Keine Datenmigration, kein Sync. Server und App rechnen ab Deployment bzw. App-Update v3; ältere Apps rechnen lokal weiter v2.
