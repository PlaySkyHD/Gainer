## 1. Reine Funktionen und Fixtures

- [ ] 1.1 `energy_calculator.dart`: Mischung mit `EnergyObservedInput`, `formulaResults`, `observed`, Begründung
- [ ] 1.2 `energy_derivation_record.dart`: gemischte Herleitung schreiben und lesen, `observedAdjustments`, Begründung
- [ ] 1.3 Fixtures `energy-calculator.json` und `energy-derivation-record.json` (gemischte Fälle, `observedAdjustmentCases`)
- [ ] 1.4 `observed_expenditure.dart` und `rate_miss_hint.dart` mit Tests (Rechenbeispiel, Halten, Schwelle, ein Fenster, zwei Anpassungen)

## 2. Backend und MCP

- [ ] 2.1 `EnergyCalculator.Calculate` mit beobachtetem Wert, `EnergyDerivationRecords` mit `observed`, Fixture-Tests
- [ ] 2.2 `RecalculationHints` vergleicht mit `formulaTdeeKcal`
- [ ] 2.3 `CalculatedTargetPlanner` mischt mit der Schätzung bis gestern, Vorschau mit `observedExpenditure`
- [ ] 2.4 `ConnectorFlowTests`: gemischte Vorschau und Übernahme, gleiche Ziele wie die reine Funktion mit der API-Schätzung, unveränderte Formelbasis

## 3. App

- [ ] 3.1 API-Modell, `ApiClient.getEnergyExpenditure`, Insights-Repository, Tages-Cache im Rechner-Feature
- [ ] 3.2 Rechner: Mischung, Zeilen „Beobachtet“, „Gesamtumsatz“, „Formel“, Grund
- [ ] 3.3 Körperziel-Zeile „Verbrauch (beobachtet)“
- [ ] 3.4 Hinweis „Rate verfehlt“ unter Essen mit „Anpassen“ und „Ausblenden“, Körper-Zeile
- [ ] 3.5 Widget-Tests inklusive Offline und Textgröße 2, Golden-Vorschau

## 4. Prüfung

- [ ] 4.1 `flutter analyze`, betroffene Tests, `dart format`
- [ ] 4.2 `dotnet format`, betroffene Backend-Tests
- [ ] 4.3 `openspec validate --strict`, Archiv und `openspec validate --specs --strict`
