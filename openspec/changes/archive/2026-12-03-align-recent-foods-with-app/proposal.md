## Why

„Zuletzt verwendet“ liefert in der App und auf dem Server unterschiedliche Listen (#545). Der Server sortiert innerhalb eines Tages nach zufälligen Eintrags-IDs, unterscheidet Groß-/Kleinschreibung und Nährwerte und schneidet vor dem Entdoppeln nach `limit * 4` Einträgen ab. Ein Assistent sieht über `list_recent_foods` damit nicht, was die App zeigt, obwohl die Tool-Beschreibung genau das verspricht. `log_food` mit `recentEntryId` trägt zudem die letzten Gramm ein statt der gewohnten Menge der Mahlzeit wie das „+“ der App.

## What Changes

- Neue reine Regel `RecentFoods` in `Gainer.Core`: Reihenfolge Tag absteigend, Mahlzeit Snacks → Frühstück, Position absteigend; Entdopplung ohne Groß-/Kleinschreibung über Name | Marke | Barcode; Werte vom neuesten Eintrag; letzte Portion und jüngste Portion je Mahlzeit (Gramm, Stück); genau `limit` verschiedene Lebensmittel.
- `INutritionQueries.GetRecentEntriesAsync` wird durch `GetRecentFoodsAsync(limit)` ersetzt; es liest die volle Historie (nur nötige Spalten) und nutzt die Regel.
- `list_recent_foods` liefert zusätzlich Stückzahl der letzten Portion und Portionen je Mahlzeit, mit passender Beschreibung.
- `log_food` mit `recentEntryId` ohne Menge trägt die gewohnte Menge der Zielmahlzeit ein, sonst die letzte Portion; Stück-Portionen ergeben Stückzahl × Stückgewicht. `save_saved_meal` nimmt die letzte Portion.
- `GET /api/v1/nutrition/recent` übernimmt Reihenfolge, Entdopplung und Anzahl bei unveränderter Form.
- App: `_recentFoodUses` wird ohne Verhaltensänderung als reine Funktion herausgelöst; das ungenutzte `recentFoods()` entfällt.
- Gemeinsame Fixture `contracts/fixtures/recent-foods.json` prüft App und Server.

Non-Goals: Darstellung der App, neue App-Funktionen, OpenAPI-Form von `GET /nutrition/recent`, Sync-Protokoll.

## Capabilities

### Modified Capabilities
- ai-connector: „Lebensmittel über MCP“ verweist auf die Regel der App; neue Anforderungen zur Regel „Zuletzt verwendet“ auf dem Server und zur Standardmenge aus einem zuletzt verwendeten Lebensmittel.

## Impact

Backend (`Gainer.Core`, `Gainer.Infrastructure`, `Gainer.Api` MCP und REST, Tests), App (`nutrition_repository.dart`, neue Domain-Datei, Tests), `contracts/fixtures/`.
