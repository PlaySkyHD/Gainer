# Tasks

## 1. Tests zuerst (rot)

- [x] 1.1 `UnitEnergyFixtureTests`: Jede Methode in `Known` ist genau eines von `IsMeasured` und `IsEstimate`
- [x] 1.2 `SharedEnergyTests` (neu, Unit): `SharedEnergy.IsHidden`/`Visible` für die sieben heutigen Methoden mit und ohne Körpergewicht wie bisher; eine unbekannte Methode (`future`) ist ohne Körpergewicht ausgeblendet und mit Körpergewicht sichtbar

## 2. Umsetzung

- [x] 2.1 `UnitEnergyMethods.IsMeasured` (`manual`, `watch`, `imported`) mit XML-Kommentar
- [x] 2.2 `SharedEnergy.IsHidden` nutzt `!IsMeasured`; Kommentar nennt #943

## 3. Prüfung

- [x] 3.1 `dotnet test tests/Gainer.UnitTests --filter "FullyQualifiedName~UnitEnergy|FullyQualifiedName~Share"` grün; vorher rot in `UnknownMethodCountsAsEstimate`; Integrationstests `Share` per PR-CI
- [x] 3.2 `openspec validate energie-positivliste-teilen --strict`
