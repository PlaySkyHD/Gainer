## 1. Kern

- [x] 1.1 `InsightAlgorithms.WeightTrendKgPerDay` ohne Rundung, `Weight` nutzt sie
- [x] 1.2 `EnergyExpenditure` mit `nutrition-complete-day-v1`, `tdee-observed-v1`, Formelbasis aus Herleitung und Rundung bei der Ausgabe
- [x] 1.3 Fixture `contracts/fixtures/observed-tdee.json` und `EnergyExpenditureTests`

## 2. Abfrage, API und MCP

- [x] 2.1 `IInsightQueries.EnergyExpenditureAsync` in `InsightQueries` mit beiden Fenstern
- [x] 2.2 `GET /api/v1/insights/energy-expenditure`, Contracts, OpenAPI neu erzeugt
- [x] 2.3 MCP-Tool `get_energy_expenditure` und Skill-Zeile (Server-Anweisungen unverändert, sie nennen keine einzelnen Tools)

## 3. Tests und Prüfung

- [x] 3.1 `InsightQueriesTests`: Tagebuch und Check-in am selben Tag, Ruhetag-Ziel, gemischtes Ziel ohne erneutes Mischen, getrennte Mindestdaten der Vorwoche, zwei Nutzer
- [x] 3.2 `InsightsControllerTests`: Standardfenster gestern, Zeitzone um Mitternacht, Zukunft abgelehnt
- [x] 3.3 `ConnectorFlowTests`: Tool mit zwei Nutzern und identischem Fenster wie die API
- [x] 3.4 `dotnet format`, betroffene Tests, `openspec validate --strict`, Archiv und `openspec validate --specs --strict`
