# Tasks

## 1. Fixture

- [x] 1.1 `contracts/fixtures/caffeine-curve.json` auf mehrtägige Eingaben umstellen (`entries` mit `dayOffset`, optional `now`), Regeln aktualisieren (7-Tage-Fenster, M/P, Tageslinie, `visible`), bestehende Fälle mit unveränderten Werten übernehmen und Beispiele 1–5 aus #752 mit `lines`/`exact` ergänzen; Prüfung: Fixture-Tests 2.2 und 4.2.

## 2. App-Domain (Dart)

- [x] 2.1 `CaffeineTimeline` (absolute Minute, Fenster, `actualAt`/`mainAt`/`withPlannedAt`, `hasPlannedAfter`) und Tagessicht `CaffeineCurve` (Tageslinie, `visible`, Tagessumme, Stichproben, gezeichneter Wert < 0,5 mg = 0) in `lib/domain/models/nutrition/caffeine_curve.dart`.
- [x] 2.2 `test/domain/nutrition/caffeine_curve_fixture_test.dart` auf das neue Format; Prüfung: `flutter test test/domain/nutrition` grün.
- [x] 2.3 `CaffeinePeriod` (Tag/Woche/Monat, Grenzen, Verschieben, Periode eines Tags, Titel) mit Unit-Tests in `test/domain/nutrition/caffeine_period_test.dart`.

## 3. App (Daten, ViewModel, UI)

- [x] 3.1 `NutritionRepository.readCaffeineBounds()` (frühester/spätester lokaler Tag mit Koffein-Eintrag); `readPreviousDay` entfällt zugunsten von `readDays(D − 7, D + 1)`; Test in `test/data/nutrition/nutrition_caffeine_test.dart`.
- [x] 3.2 `NutritionViewModel.caffeineCurve` aus 7 Vortagen und Folgetag mit `now` aus `repository.clock()`; Zeile sichtbar bei Restkoffein; Tests in `test/ui/nutrition/nutrition_caffeine_test.dart` (AK 2, 4, 5).
- [x] 3.3 `CaffeineHistoryViewModel`: Zoom, Periode, Blockladen (31 + 7 Tage), Grenzen, Laden/Fehler/Erneut versuchen; Tests mit begrenzten Repository-Aufrufen (AK 7, 13) in `test/ui/nutrition/caffeine_history_test.dart`.
- [x] 3.4 Seiten-Widget: `PageView` je Zoomstufe mit Einrasten/Federn, Segment „Tag | Woche | Monat“, Pinch, Periodentitel, „Zu …“, Linien M/P, „Jetzt“, Legende, Achsen je Zoomstufe, Lade-/Fehlerzustand, VoiceOver-Anpassen, reduzierte Bewegung (`animate`); Widget-Tests für AK 2, 3, 6, 8–13 und Textgrößen 1,3/1,5/2,0.
- [x] 3.5 Goldens `test/ui/nutrition/nutrition_caffeine_golden_test.dart`: Tag mit beiden Linien und „Jetzt“, Woche, Monat; lokal `flutter test --tags golden` ohne Laufzeitfehler, Referenzen aus CI `goldens.yml` (x86-64-Linux).
- [x] 3.6 `flutter analyze`, `dart format --set-exit-if-changed lib test`, `python3 scripts/check_dart_cognitive_complexity.py`, betroffene Ernährungstests grün.

## 4. Server und MCP

- [x] 4.1 `src/Gainer.Core/Nutrition/CaffeineCurve.cs`: `CaffeineTimeline` und Tagessicht `CaffeineCurve` analog zur App.
- [x] 4.2 `CaffeineCurveFixtureTests` auf das neue Format plus Unit-Tests für Timeline-Stundenwerte; Prüfung: `dotnet test tests/Gainer.UnitTests --filter Caffeine` grün.
- [x] 4.3 `get_caffeine` nach neuer Regel (`day − 7` bis `day + 1`, jetzt aus `TimeProvider`), Beschreibung angepasst; neues Tool `get_caffeine_timeline`; Tool-Liste in `ConnectorFlowTests`; Integrationstests in `ConnectorFlowTests.Caffeine.cs` (Server-Uhr gesetzt, Bereich, 31-Tage-Grenze, `from` > `through`, Nutzertrennung) grün.
- [x] 4.4 Skill `src/Gainer.Api/Mcp/Skills/fitness-data-principles/SKILL.md`: Fragezeile für mehrere Tage und Regeln zu M/`withPlannedMilligrams`/7 Vortagen; übrige Skills per `git grep -n -i 'caffeine' -- src/Gainer.Api/Mcp` geprüft.

## 5. Abschluss

- [x] 5.1 `openspec validate add-caffeine-multi-day --strict` und `graphify update .`.
