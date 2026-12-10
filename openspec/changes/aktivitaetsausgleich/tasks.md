# Tasks

## 1. Regel und Fixture

- [x] 1.1 Fixture `contracts/fixtures/activity-adjustment.json` mit allen Randfällen des Issues (aus, ohne Daten, 0 kcal, 6 von 7 Tagen, 0-Werte im Verlauf, 202,5 → 203, −382,5 → −250, +1.328 → +1.000, −135 → −34 g, Trainingstag gestern/Ruhetag heute, Version ohne Ruhetag-Ziel, geänderte Tagesart, D ohne Version, an beiden Grenzen knapp innerhalb, genau darauf und über die Rundung hinweg) und dem Fall „im Mittel null“; Präzision und Rundung dokumentiert
- [x] 1.2 Dart `apps/mobile/lib/domain/models/nutrition/activity_adjustment.dart` mit Fixture-Test `test/domain/nutrition/activity_adjustment_fixture_test.dart` (grün)
- [x] 1.3 C# `src/Gainer.Core/Nutrition/ActivityAdjustment.cs` mit Fixture-Test `tests/Gainer.UnitTests/ActivityAdjustmentFixtureTests.cs` (grün)

## 2. Feld und Sync

- [x] 2.1 App: `NutritionTargetVersion.activityAdjustment` (fromJson/toJson/copyWith), Sync-Codec sendet den Wert immer, `nativeSyncProtocolVersion` auf 16 mit Kommentar; Tests in `test/domain/nutrition/nutrition_test.dart`, `test/data/sync/sync_payload_codec_test.dart` und Zusammenführung
- [x] 2.2 Server: Entity-Spalte, `AppDbContext`, Migration `AddActivityAdjustment`, Sync-Payload `bool?`, Draft, Snapshots, Handler (neu `?? false`, gespeichert bei `null` unverändert), `NutritionTargetVersionResponse`, OpenAPI; `SyncProtocol`/`SyncResourceProtocol` 16; Integrationstests für Mutation ohne und mit Feld, ältere App ohne Konflikt, Nutzerisolation, Migrationstest (`dotnet test` gefiltert)
- [x] 2.3 App: Ziel-Editor speichert den Schalter, Rechner-Übernahme behält den Wert der heutigen Version; Repository-Tests

## 3. Tagesziel mit Ausgleich

- [x] 3.1 App: `ActivityHistory`, `dayTarget` mit `target`/`baseTarget`/`activityAdjustment`; Aufrufer `nutrition_repository.dart`, `nutrition_averages.dart`, `week_review.dart` (+ `week_review_source.dart`), `calendar_view_model.dart` mit Aktivität und Tagesarten der 29 Vortage; Tests je Aufrufer (Tageskarte, Durchschnitt, Wochenrückschau, Kalender, Einschalten heute lässt gestern unverändert)
- [x] 3.2 Server: `DayTarget.On` mit Ausgleich, Eingaben aus `DailyActivityDay`, Tagesarten und Projektion der 29 Vortage; `NutritionAverages`, `WeekReviewQueries`; `InsightQueries` bleibt ohne Ausgleich; Unit- und Integrationstests inkl. „tdee-observed unverändert“

## 4. Oberfläche

- [x] 4.1 Ziel-Editor: Schalter, Fußtext, deaktiviert ohne Health-Freigabe mit Grund und „Apple Health verbinden“; Widget-Tests (an/aus, ohne Freigabe, Ausschalten möglich, Textgröße 2)
- [x] 4.2 Tageskarte: Zeile „Aktivitätsausgleich“ für alle Status, Farbe nur bei Plus, Semantik, Stapeln ab Textgröße > 1,5; Widget-Tests bei 1,0, 1,3, 1,5 und 2,0; Golden mit positivem und negativem Ausgleich (fester Mittag)
- [x] 4.3 Sheet „Aktivitätsausgleich“ mit Basis, Gestern, Anrechnung, Vorschau, Fußtext und „In den Zielen einstellen“; Widget-Tests in allen Zuständen und Textgröße 2
- [x] 4.4 Übersicht: Zusatz „inkl. ±N Aktivität“ auf der Ernährungskarte; Widget-Test

## 5. MCP

- [x] 5.1 `get_nutrition_days` mit `AppliedTarget.ActivityAdjustment`, `get_nutrition_averages` und `get_week_review` mit Ausgleich, `get_nutrition_targets` mit `activityAdjustment`; `ConnectorFlowTests` mit zwei Nutzern und Gleichheit zur Fixture
- [x] 5.2 `set_nutrition_targets` mit `activityAdjustment` und Protokollsperre 16, `apply_calculated_nutrition_targets` übernimmt den Wert, gleiche Werte eines berechneten Ziels bleiben berechnet, die Bestätigung nennt das Ausschalten; `ConnectorFlowTests` (Bestätigung, älteres Schreibgerät, ohne Feld aus, nur Schalter am berechneten Ziel)
- [x] 5.4 Umschalten setzt die berechnete Zielphase fort: `phaseStart` (App) und `CalculatedSince` (Server) mit gemeinsamer Fixture `calculated-since.json`, der Hinweis zur Neuberechnung zählt das Alter ab ihrem ersten Tag, „Ausblenden“ gilt für die ganze Zielphase; `set_nutrition_targets` ohne Änderung meldet `Unchanged`; Tests (Fixture in App und Server, Widget-Test des Hinweises, `ConnectorFlowTests` mit zwei Nutzern)
- [x] 5.3 Beschreibungen (`list_check_ins`, `get_nutrition_days`, `set_nutrition_targets`) und Skills `fitness-data-principles/SKILL.md`, `nutrition-energy-macros/SKILL.md`; `ConnectorFlowTests` der Skills grün

## 6. Abschluss

- [x] 6.1 `flutter analyze`, `dart format --set-exit-if-changed`, betroffene Testordner, `python3 scripts/check_dart_cognitive_complexity.py`, `dotnet build` ohne Warnungen, gefilterte `dotnet test`, `openspec validate aktivitaetsausgleich --strict`
- [x] 6.2 `graphify update .` nach den Codeänderungen

## Workflow follow-up

- Archivieren mit `openspec archive aktivitaetsausgleich -y` und `openspec validate --specs --strict` vor dem Review vor dem Push.
- Beim Merge die nächste freie Sync-Protokollnummer prüfen (heute 16; #831 kann sie vorher belegen).
- Nachweis auf dem Gerät (TestFlight): Ausgleich einschalten, Tageskarte am Folgetag, Offline-Umschalten.
