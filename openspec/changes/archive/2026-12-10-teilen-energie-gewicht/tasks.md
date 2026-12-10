# Tasks

## 1. Momentaufnahme

- [x] 1.1 `SharedEnergy.Visible`/`IsHidden` und `EnergyHidden` an `SharedWorkout`, `SharedUnit` und `SharedCardioSession`; `ShareWorkoutSnapshots.Build`, `ShareCardioSnapshots.Session` und `SharePeriods.Units` lassen geschätzte Energie ohne Körpergewicht weg. Prüfung: Unit-Tests in `ShareWorkoutHeartRatesTests`, `ShareCardioSnapshotsTests` und `SharePeriodSnapshotsTests` (`met` ohne/mit Körpergewicht, `watch` ohne, Cardio `speed`/`power`/`heartRate`/`met` gegen `watch`/`imported`, Woche gemischt), vor dem Fix rot.
- [x] 1.2 Ende-zu-Ende mit Postgres: Ein Link ohne Körpergewicht für ein Training mit `met` speichert keine Energie, mit Körpergewicht schon. Prüfung: `ShareSnapshotTests` und `ConnectorFlowTests.ShareLinks` (zwei Nutzer, bestehende Fälle grün).

## 2. Seite

- [x] 2.1 Fuß nennt „geschätzte Energie“ unter „Ausgeblendet“, wenn ein Kennzeichen gesetzt ist; „Einheiten“ der Woche zeigt „ausgeblendet“. Prüfung: `SharePageTests` (Training, Tag, Woche, Cardio; ohne Kennzeichen kein Eintrag).

## 3. MCP

- [x] 3.1 `GainerShareTools.Summary` nennt „geschätzte Energie“ wie der Fuß; Tool-Beschreibung von `create_share_link` nennt die Regel. Prüfung: `ConnectorFlowTests.ShareLinks` (Zusammenfassung ohne und mit `includeBodyWeight`, Tool-Beschreibung).

## 4. App

- [x] 4.1 Untertitel „Ohne Körpergewicht fehlt auch geschätzte Energie.“ unter dem Schalter „Körpergewicht“ im Sheet von Training und Tag; `cardioShareContents` nennt „Energie“ nur bei gemessener oder eingetragener Energie. Prüfung: `test/ui/sharing/share_link_sheet_test.dart`, `test/domain/sharing/share_link_cardio_test.dart`, Goldens in `test/ui/sharing` neu erzeugt (x86-64-Linux), `flutter analyze`, `dart format`.

## 5. Datenschutz

- [x] 5.1 `deploy/Caddyfile`: Satz zum Rückschluss ersetzt, Cardio-Absatz nennt gemessene oder eingetragene Energie; Delta der Spec `ios-app` nachgezogen; Edge-Smoke in `.github/workflows/ci.yml` prüft den neuen Satz und das Fehlen von „ungefähr zurückrechnen“. Prüfung: lokaler `grep` auf die Caddyfile; der CI-Job „Edge smoke“ belegt am PR-Head.

## 6. Abschluss

- [x] 6.1 `dotnet format --verify-no-changes`, Build ohne Warnungen, betroffene Testklassen grün, `openspec validate teilen-energie-gewicht --strict`.
