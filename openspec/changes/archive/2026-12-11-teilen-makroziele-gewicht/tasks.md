# Tasks

## 1. Momentaufnahme

- [x] 1.1 `SharedMacros.VisibleTarget`/`TargetMacrosHidden`, `SharePeriods.AverageTarget` und die Kennzeichen `SharedDay.TargetMacrosHidden`, `SharePeriodNutritionDay.TargetMacrosHidden` und `SharedPeriodNutrition.TargetMacrosHidden`; `SharePeriods.Nutrition` und `ShareWeekSnapshots.Explained` nutzen das mittlere Ziel ohne Makros, sobald ein Tag betroffen ist. Prüfung: Unit-Tests in `SharePeriodSnapshotsTests` (Regel, Woche gemischt mit Eiweiß-Tagen und „Kurz erklärt“, Monat); den roten Lauf vor dem Fix belegen die Tests aus 1.2.
- [x] 1.2 `ShareDaySources` und `SharePeriodSources.NutritionDay` wenden die Regel mit der Herkunft der Zielversion an. Prüfung: `ShareSnapshotTests` mit Postgres (Tag mit berechnetem Ziel im Gewichtszweig des Fettziels ohne und mit Körpergewicht, Tag mit von Hand gesetztem Ziel, Woche gemischt), vor dem Fix rot.

## 2. Seite

- [x] 2.1 Fuß nennt „Makroziele“ unter „Ausgeblendet“; Karte „Makros“ des Tages mit Hinweis; „Makros je Tag“ ohne Strich an Tagen ohne sichtbares Makroziel. Prüfung: `SharePageTests` (Tag berechnet und von Hand, Woche gemischt, Monat).

## 3. MCP

- [x] 3.1 `GainerShareTools.Summary` nennt „Makroziele“ wie der Fuß; Tool-Beschreibung von `create_share_link` nennt die Regel. Prüfung: `ConnectorFlowTests.ShareLinks` (Tag ohne und mit `includeBodyWeight`, Tool-Beschreibung, zwei Nutzer).

## 4. Abschluss

- [x] 4.1 `dotnet format --verify-no-changes`, Build ohne Warnungen, betroffene Testklassen grün, `openspec validate teilen-makroziele-gewicht --strict`.
