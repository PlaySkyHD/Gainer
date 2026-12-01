## 1. Vertrag

- [x] 1.1 Fixture `energy-calculator.json`: Regel und Fälle `gemischt-formel-ohne-kohlenhydrate` und `gemischt-makros-ueber-dem-ziel`; Rot im C#-Fixture-Test vor dem Fix

## 2. Rechner

- [x] 2.1 C# `EnergyCalculator`: nur die effektive Rechnung prüft Verlustgrenze und Makros, die reine Formel neben einer Mischung begrenzt Kohlenhydrate auf 0 g
- [x] 2.2 Dart `EnergyCalculator`: gleiches Verhalten

## 3. Prüfung

- [x] 3.1 `dotnet test` (Unit, Rechner und Herleitung) nach neuem Build grün, `dotnet format --verify-no-changes`
- [x] 3.2 `flutter test` für Rechner und Herleitung grün, `flutter analyze`, `dart format`
- [x] 3.3 `openspec validate fix-formula-macros-clamp --strict`
