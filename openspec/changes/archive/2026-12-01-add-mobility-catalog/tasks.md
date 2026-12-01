# Tasks

## 1. Daten und Backend

- [x] 1.1 `mobility-catalog.v1.json` mit 78 Einträgen, `EXERCISE-CATALOG-NOTICE.md` um „Mobilitätskatalog“ ergänzen. Prüfung: Katalogtest (Vollständigkeit, eindeutige IDs und Namen, Stichproben-UUIDv5).
- [x] 1.2 Entität, `AppDbContext`-Konfiguration, Seed, Migration `AddMobilityCatalog`, `dotnet format`. Prüfung: Integrationstest gegen PostgreSQL.
- [x] 1.3 Endpunkt `GET /api/v1/mobility-exercises`, OpenAPI neu erzeugt. Prüfung: Integrationstest, Authentifizierung erforderlich.
- [x] 1.4 MCP-Tool `search_mobility_exercises` und Skill-Zeile. Prüfung: `ConnectorFlowTests` mit zwei Nutzern.

## 2. App

- [x] 2.1 Modell, Provider mit lokalem Cache. Prüfung: Modell- und Provider-Test (offline aus dem Cache).
- [x] 2.2 Segment „Kraft · Dehnen & Mobilität“ mit Suche, Filter und Detail-Sheet. Prüfung: Widget-Test mit Textgröße 2.

## 3. Spec

- [x] 3.1 `openspec validate add-mobility-catalog --strict`, im selben PR archivieren, danach `openspec validate --specs --strict`.
