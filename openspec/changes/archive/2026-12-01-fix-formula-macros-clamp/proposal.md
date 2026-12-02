## Why

Mit beobachtetem Gesamtumsatz rechnet `kcal-calc-v1` zusätzlich die reine Formel für `formulaResults`. Bleiben dort nach Eiweiß und Fett am Ruhetag keine Kohlenhydrate übrig, wirft der ganze Aufruf `macrosExceedEnergy`, obwohl die gemischten Ziele gültig sind (#469, gefunden im Review von #463). Der Nutzer bekommt dann einen Fehler statt übernehmbarer Ziele.

## What Changes

- C# `EnergyCalculator.Calculate` und Dart `EnergyCalculator.derive`: Nur die effektive Rechnung (gemischt oder, ohne Beobachtung, die Formel) prüft negative Kohlenhydrate und wirft `macrosExceedEnergy`. Die reine Formel neben einer Mischung begrenzt Kohlenhydrate auf 0 g.
- Formel-Gesamtumsatz, Formel-Kalorienziele, Eiweiß und Fett in `formulaResults` bleiben unverändert.
- Fixture `energy-calculator.json`: Regel ergänzt, Fall `gemischt-formel-ohne-kohlenhydrate` (gültige Mischung, Formel-Ruhetag 0 g) und `gemischt-makros-ueber-dem-ziel` (ungültiger effektiver Wert, Fehler bleibt).

## Capabilities

### New Capabilities

### Modified Capabilities
- `nutrition-targets`: `formulaResults` begrenzen Kohlenhydrate auf 0 g; nur der effektive Wert löst `macrosExceedEnergy` aus.

## Impact

- Backend: `src/Gainer.Core/Nutrition/EnergyCalculator.cs`.
- App: `apps/mobile/lib/domain/models/nutrition/energy_calculator.dart`.
- Vertrag: `contracts/fixtures/energy-calculator.json`. Keine API-, Datenbank- oder Oberflächenänderung; gespeicherte Herleitungen bleiben lesbar.
