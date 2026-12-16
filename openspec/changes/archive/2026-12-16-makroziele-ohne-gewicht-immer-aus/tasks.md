# Tasks

## 1. Tests zuerst (rot)

- [x] 1.1 `SharePeriodSnapshotsTests`: Regel `TargetMacrosHidden`/`VisibleTarget` ohne Herkunft; ohne Körpergewicht nur kcal, auch für ein von Hand gesetztes Ziel; Woche mit nur noch kcal je Tag
- [x] 1.2 `ShareSnapshotTests`: Tag mit Herkunft „Manual“ (2.500 kcal, 160 g Eiweiß, 70 g Fett) ohne Körpergewicht enthält nur das kcal-Ziel, Fuß „Makroziele“ und Kartenhinweis; Woche mit Montag „von Hand“ und Dienstag „berechnet“ enthält je Tag nur kcal und mittleres Ziel nur kcal; mit Körpergewicht bleiben die Makroziele
- [x] 1.3 Seite eines Tages mit von Hand gesetztem Ziel ohne Körpergewicht nennt „Makroziele“ im Fuß und den Kartenhinweis, Woche ohne Strich am Ziel: geprüft end-to-end in `ShareSnapshotTests` (`SharePageTests` rendert eine fertige Momentaufnahme, der Renderer hängt nicht von der Herkunft ab und bleibt unverändert)
- [x] 1.4 `ConnectorFlowTests.ShareLinks`: Link von Nutzer A mit berechnetem Ziel zeigt ohne Körpergewicht nur kcal; die Zusammenfassung für Nutzer B mit von Hand gesetztem Ziel nennt „Makroziele“; Nutzer B sieht die Links von A nicht

## 2. Umsetzung

- [x] 2.1 `SharedMacros.TargetMacrosHidden(withBodyWeight)` und `VisibleTarget(target, withBodyWeight)` ohne Herkunft, XML-Kommentare (#935)
- [x] 2.2 `ShareSnapshotBuilder` und `SharePeriodSources.NutritionDay` ohne Herkunft; `ShareDaySources.IsManual` entfernen
- [x] 2.3 Beschreibung von `create_share_link` in `GainerShareTools.cs`

## 3. Prüfung

- [x] 3.1 `dotnet test tests/Gainer.UnitTests` und `dotnet test tests/Gainer.IntegrationTests --filter "FullyQualifiedName~Share"` grün
- [x] 3.2 `git grep -n "IsManual\|bool manual" -- src/Gainer.Core/Sharing src/Gainer.Api/Sharing` ohne Treffer für die Makroregel
- [x] 3.3 `openspec validate makroziele-ohne-gewicht-immer-aus --strict`
