## Why

Ein berechnetes Kalorienziel veraltet, wenn sich Körperziel, Gewicht oder Aktivität ändern (#418, Teil von #410). Die App soll dann eine Neuberechnung vorschlagen, große Sprünge schrittweise machen und nie still überschreiben.

## What Changes

- Reine Funktion `RecalculationHints` in Dart und C# mit gemeinsamer Fixture `recalculation-hint.json`: Auslöser Körperziel (ID oder Snapshot), Gewicht, Gesamtumsatz, Alltagsstufe, nächster Schritt einer Begrenzung und Alter; 14 Tage Ruhezeit außer beim Körperziel.
- Neuberechnung mit gespeicherten eigenen Angaben; nur zuvor übernommene Vorschläge folgen den aktuellen aus #415.
- Hinweiszeile unter der Ziel-Karte unter Essen und an „Kalorienziel berechnen“ am Körperziel. Antippen öffnet den Rechner als Neuberechnung, „Ausblenden“ schiebt 14 Tage auf (lokal je Konto und Zielphase).
- Begrenzung auf ±200 kcal um das bisherige Hauptziel im Rechner, gespeichert als eigener Block `recalculationLimit` der Herleitung (C#, Dart, Fixture), getrennt von Nutzeranpassungen; „Vollen Wert übernehmen“ bleibt möglich.
- Die frühere einmalige Vorbelegung des Rechners (`initialAdjustment`) entfällt; die Begrenzung gilt für jede Rechnung der Neuberechnung.
- MCP: `get_nutrition_targets` liefert `recalculationHint` für das heutige berechnete Ziel.

## Capabilities

### Modified Capabilities

- `nutrition-targets`: Neuberechnung vorschlagen, Begrenzung in der Herleitung und im Rechner, Anzeige der Begrenzung.
- `ai-connector`: Hinweis zur Neuberechnung in `get_nutrition_targets`.

## Impact

App (`domain/models/nutrition`, `ui/features/nutrition`, `ui/features/body`, Ernährungs-Einstellungen), Core (`EnergyDerivationRecords`, `RecalculationHints`), MCP (`GainerNutritionTools`, `RecalculationHintReader`), Fixtures. Keine Migration, kein neues Sync-Protokoll; das Ausblenden liegt nur auf dem Gerät.
