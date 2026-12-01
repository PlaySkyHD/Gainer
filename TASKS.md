# Coach-Sitzung: Lücken in Rechner, MCP und Apple-Health-Import

Branch `feat/coach-calculator-health`. Eine Zeile je Punkt des Auftrags; Befunde und Entscheidungen darunter.

## Checkliste

- [ ] 1. Flexibles Tempo: `ratePercent` (% des Gesamtumsatzes) neben slow/moderate/fast, harte Grenze 1,0 % KG/Woche beim Abnehmen im Rechner, Ergebnis immer mit kcal, % KG/Woche und kg/Woche
- [ ] 2. `bodyFatPercent` als Eingabe von Vorschau und Übernahme, Herkunft in `inputOrigins`, Katch-McArdle, Eiweiß je kg fettfreie Masse als Zusatzangabe
- [ ] 3. Alle fehlenden Eingaben in einem Fehler, jede mit Weg zum Nachtragen
- [ ] 4. Rückfall auf die Werte der Herleitung des aktuellen berechneten Ziels (Herkunft `previousTarget`)
- [ ] 5. Mehrere Szenarien in einer Vorschau, Wochen bis zum Zielgewicht als Spanne
- [ ] 6. BodyGoal-Hinweis nur bei echter Zieländerung (Test)
- [ ] 7. Memory-Tools prüfen (nur Bericht, keine Änderung)
- [ ] 8. Cardio-Einheiten aus Apple Health automatisch importieren, ohne Dubletten
- [ ] 9. Schritte und aktive Energie je Tag aus Apple Health, unabhängig vom Gewicht; `list_check_ins` liefert sie
- [ ] Doku: Tool-Beschreibungen, Server-Anweisungen, Skills `fitness-data-principles` und `nutrition-energy-macros`, OpenSpec
- [ ] Prüfungen: Unit-, Integrations- und App-Tests der betroffenen Bereiche; Regressionsfälle slow/moderate/fast unverändert

## Befunde

- Punkt 6: `RecalculationHints.GoalKey` (`src/Gainer.Core/Nutrition/RecalculationHints.cs`) enthält die Ziel-ID; ein neu angelegtes, gleiches Ziel bekommt eine neue ID und löst `BodyGoal` aus. Gleiches in `recalculation_hint.dart`.
- Punkt 7: `get_user_memory`, `save_user_memory`, `delete_user_memory` sind implementiert (`src/Gainer.Api/Mcp/GainerMemoryTools.cs`) und registriert (`src/Gainer.Api/Composition/GainerConnectorExtensions.cs:84`). Commit `8a7465f4` kam erst mit PR #443 (`b3dafde5`) auf `main`; Deploy production lief 2026-12-01 09:50–09:55 UTC. Die Coach-Sitzung lief gegen den älteren Stand oder eine zwischengespeicherte Tool-Liste. Lesetokens sehen `get_user_memory` (ReadOnly), Schreibtools nur mit Schreibrecht (Filter in `GainerConnectorExtensions.cs`).
- Punkt 9: Schritte landen nur in einem bestehenden Check-in, und ein Check-in braucht ein Gewicht (`DailyCheckIn.WeightKg` nicht null). `BodyRepository.updateSteps` bricht ohne Check-in ab, `HealthStepsSync.syncRecent` geht nur über vorhandene Check-ins der letzten 7 Tage. Ohne Check-ins im Fenster gibt es 0 Schritttage. Aktive Energie wird gar nicht gelesen.
- Punkt 8: Strava ist nur Export (Gainer → Strava). HealthKit-Workouts werden nur geschrieben (Export), nie gelesen. Kein Observer-/Anchored-Query, keine Background Delivery.
- Kein Code unterscheidet „schlanke“ Nutzer; die Spanne 0,5–0,7 % steht nur im Skill `nutrition-energy-macros`.
- Parallele Körperzusammensetzung: PR #457 (`feat/issue-409-body-composition`, offen) und der Thread „Import Body Composition from HealthKit“ (Branch `feat/import-health-body-composition`, uncommittet). Beide nicht gemergt.
