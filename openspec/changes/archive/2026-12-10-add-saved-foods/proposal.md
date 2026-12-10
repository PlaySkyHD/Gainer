## Why

Gainer kennt kein dauerhaftes, nutzergebundenes Lebensmittel. Ein unbekannter Barcode lässt sich nur als einmaliger Eintrag erfassen, häufige Lebensmittel lassen sich nicht merken, und über MCP lässt sich kein Lebensmittel anlegen oder merken (#828, Parent #817). Dieser Change liefert den Datenvertrag „gespeichertes Lebensmittel“ mit Sync, Server und MCP; die App-Oberfläche folgt in #829.

## What Changes

- Neue kontogebundene Sync-Ressource `SavedFood` (App-Aggregat `saved-food`): eigenes Lebensmittel (`Own`) oder gemerktes Katalog-Lebensmittel (`Bls`, `OpenFoodFacts`) mit Name, Marke, fester Kategorie, Werten je 100 g, bis zu 10 Portionen, bis zu 5 Barcodes und Status aktiv/archiviert. Operationen `saveSavedFood` (Anlegen, Ersetzen, Wiederherstellen) und `archiveSavedFood`.
- Grenzen wie im Vertrag aus #828, außer wo der Snapshot sonst einen ungültigen Eintrag ergäbe: Marke bis 160 Zeichen, Portionsgewicht bis 5.000 g, `sourceProvider` bis 46 Zeichen (Begründung im Design). Höchstens 1.000 aktive gespeicherte Lebensmittel je Nutzer; Barcodes unter den aktiven eines Nutzers eindeutig. Fehlercodes `saved_food_barcode_taken` (nennt das andere Lebensmittel) und `saved_food_limit_reached`.
- Gemeinsame Regeln für App und Server mit Fixture `contracts/fixtures/saved-foods.json`: Validierung, `valuesEditedByUser`, Standardmenge und Snapshot für Einträge und Gericht-Bestandteile.
- Sync-Protokoll 13; ältere Apps erhalten für `SavedFood` `upgrade_required`.
- App-Datenschicht ohne Oberfläche: Modell, Codec, Drei-Wege-Merge, Konfliktwiederherstellung, Repository-Methoden in `NutritionRepository` (Logik in `SavedFoodRepository`).
- MCP: neue Tools `list_saved_foods`, `save_saved_food`, `archive_saved_food`; `get_food_by_barcode` prüft zuerst gespeicherte Lebensmittel, `search_foods` liefert `savedMatches`, `log_food` und `save_saved_meal` nehmen `savedFoodId`. Schreiben mit gespeicherten Lebensmitteln nur mit Schreibgerät ab Protokoll 13.
- Datenschutzerklärung nennt eigene und gespeicherte Lebensmittel; Guidance und MCP-Skills nennen die neuen Tools.
- Die App prüft Produktnamen von Einträgen und Gericht-Bestandteilen künftig bis 200 Zeichen und Marken von Einträgen bis 160 Zeichen, wie der Server.

## Capabilities

### New Capabilities

### Modified Capabilities

- `meal-tracking`: Gespeicherte Lebensmittel (Datenregeln, Grenzen, Standardmenge, Snapshot); Wiederverwendung über gespeicherte Lebensmittel.
- `offline-sync`: Ressource `SavedFood` in Protokoll 13, Zusammenführen und Konflikte, Payload-Parität.
- `ai-connector`: Lesen und Schreiben gespeicherter Lebensmittel, gespeicherte Lebensmittel in Suche, Barcode, `log_food` und `save_saved_meal`, Protokollschutz.

## Impact

- Backend: Core-Domäne `SavedFoods.cs`, Konstanten in `NutritionLimits`, `ResourceKind.SavedFood = 18`, Protokoll 13, Migration `AddSavedFoods`, Handler, Queries, Sync-Executor/-Processor, Connector-Writer, Kontolöschung, MCP-Tools, Guidance und Skills.
- App: Domänenmodell `saved_food.dart`, Codec, Merge, Konfliktwiederherstellung, Sync-Repository, `SavedFoodRepository`, Protokoll 13, Längengrenzen von Einträgen und Gericht-Bestandteilen.
- Datenschutzseite in `deploy/Caddyfile`. Privacy Manifeste von Runner und Widget bleiben unverändert (keine neue Datenkategorie, keine Required-Reason-API; das Widget liest keine gespeicherten Lebensmittel).
- Export über den Change Feed enthält die Ressource; Kontolöschung entfernt sie samt Portionen und Barcodes.
