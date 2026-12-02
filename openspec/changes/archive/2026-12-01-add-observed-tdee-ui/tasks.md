## 1. Reine Funktionen und Fixtures

- [x] 1.1 `energy_calculator.dart`: Mischung mit `EnergyObservedInput`, `formulaResults`, `observed`, Begründung
- [x] 1.2 `energy_derivation_record.dart`: gemischte Herleitung schreiben und lesen, `observedAdjustments`, Begründung
- [x] 1.3 Fixtures `energy-calculator.json` und `energy-derivation-record.json` (gemischte Fälle, `observedAdjustmentCases`)
- [x] 1.4 `observed_expenditure.dart` und `rate_miss_hint.dart` mit Tests (Rechenbeispiel, Halten, Schwelle, ein Fenster, zwei Anpassungen)

## 2. Backend und MCP

- [x] 2.1 `EnergyCalculator.Calculate` mit beobachtetem Wert, `EnergyDerivationRecords` mit `observed`, Fixture-Tests
- [x] 2.2 `RecalculationHints` vergleicht mit `formulaTdeeKcal`
- [x] 2.3 `CalculatedTargetPlanner` mischt mit der Schätzung bis gestern, Vorschau mit `observedExpenditure`
- [x] 2.4 `ConnectorFlowTests`: gemischte Vorschau und Übernahme, gleiche Ziele wie die reine Funktion mit der API-Schätzung, unveränderte Formelbasis

## 3. App

- [x] 3.1 API-Modell, `ApiClient.getEnergyExpenditure`, Insights-Repository, Tages-Cache im Rechner-Feature
- [x] 3.2 Rechner: Mischung, Zeilen „Beobachtet“, „Gesamtumsatz“, „Formel“, Grund
- [x] 3.3 Körperziel-Zeile „Verbrauch (beobachtet)“
- [x] 3.4 Hinweis „Rate verfehlt“ unter Essen mit „Anpassen“ und „Ausblenden“, Körper-Zeile
- [x] 3.5 Widget-Tests inklusive Offline und Textgröße 2, Golden-Vorschau

## 4. Prüfung

- [x] 4.1 `flutter analyze`, betroffene Tests, `dart format`
- [x] 4.2 `dotnet format`, betroffene Backend-Tests
- [x] 4.3 `openspec validate --strict`, Archiv und `openspec validate --specs --strict`
