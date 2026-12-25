## 1. Gemeinsame Regeln

- [x] 1.1 Fixture `contracts/fixtures/week-streak.json` (Serie, Zielwechsel, Pausen zusammenfassen) und Pausenfälle in `training-schedule.json`
- [x] 1.2 Core: Pausen, Zielverlauf, Serie, Vorschau, Validierung (`WeekStreakFixtureTests`, `TrainingScheduleFixtureTests`, `TrainingScheduleValidationTests`, Property-Test)
- [x] 1.3 App-Domäne: dieselben Regeln (`week_streak_fixture_test.dart`, `training_schedule_fixture_test.dart`); differenzieller Vergleich Dart gegen C# mit festem Seed

## 2. Server

- [x] 2.1 Tabellen, Migration, Handler, Abfragen, Kontolöschung, Protokoll (`TrainingScheduleApiTests`, `AccountDeletionTests`, `SyncContractTests`, zwei Nutzer)
- [x] 2.2 Wochenziel der Woche in der Rückschau und Serie im Rückschau-Tool (Integrationstest)
- [x] 2.3 MCP: Lesefelder, `save_training_break`, `delete_training_break`, Zielverlauf in `save_training_schedule`, Skills und Anweisungen (`ConnectorFlowTests` mit zwei Nutzern)

## 3. App: Daten

- [x] 3.1 Repository, Codec, Protokoll, Zusammenführen (`training_schedule_repository_test.dart`, `training_sync_codec_test.dart`, `three_way_merge_training_test.dart`)
- [x] 3.2 Tagesart, Erinnerungen, Widget „Heute“, „Heute wichtig“ (`day_target_test.dart`, `reminder_plan_test.dart`, `today_widget_snapshot_test.dart`, `day_hint_test.dart`)

## 4. App: Oberfläche

- [x] 4.1 Heute-Karte mit Serie und Pause, Menü und Kontext-Sheet (`training_break_test.dart`, Golden)
- [x] 4.2 Sheets „Pausen“ und „Pause eintragen“, Zeile im Editor, Hinweis beim Löschen des Rhythmus (`training_break_test.dart`, Textgröße 2,0)
- [x] 4.3 Kalendertag, Monatsmarken und Editor-Vorschau (`calendar_view_model_test.dart`, `calendar_screen_test.dart`, `training_break_test.dart`)
- [x] 4.4 Wochenrückschau (`week_review_visuals_test.dart`, `week_review_view_model_test.dart`)
