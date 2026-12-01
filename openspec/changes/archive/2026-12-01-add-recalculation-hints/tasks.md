## 1. Bausteine

- [x] 1.1 Begrenzung `recalculationLimit` in `EnergyDerivationRecord` (Dart) und `EnergyDerivationRecords` (C#) mit neuen Fixture-Fällen
- [x] 1.2 Reine Funktion `RecalculationHints` in Dart und C# mit Fixture `recalculation-hint.json`

## 2. App

- [x] 2.1 Prüfung und Ausblenden in `EnergyCalculatorFeature`, Speicher in den Ernährungs-Einstellungen
- [x] 2.2 Rechner als Neuberechnung: aktuelle Vorschläge, Begrenzung, „Vollen Wert übernehmen“
- [x] 2.3 Hinweiszeile unter der Ziel-Karte und am Körperziel, Begrenzung im Herleitungs-Sheet

## 3. MCP

- [x] 3.1 `recalculationHint` in `get_nutrition_targets`, Skill-Hinweis, `ConnectorFlowTests`

## 4. Prüfen

- [x] 4.1 Unit-Tests je Auslöser knapp unter und über der Grenze, Ruhezeit, Ausblenden, Kontowechsel, Deckel
- [x] 4.2 Widget-Tests, Textgröße 1,3 und 2,0, Goldens und lesbare Vorschau
- [x] 4.3 `openspec validate --specs --strict` nach dem Archivieren
