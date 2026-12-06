# Tasks

## 1. Backend

- [x] 1.1 `NutritionMealTimes` (Standardzeiten, „HH:mm“) und `NutritionEntry.LocalTime`, `NutritionEntryInput.LocalTime` mit Minutenprüfung, Snapshot-Feld mit Converter (D1–D3); Unit-Tests für Standardzeiten, Parsen und Ablehnung von Sekunden.
- [x] 1.2 Handler-Auflösung fehlender Uhrzeiten (D2) und Sync-Payload; Integrationstest gegen Postgres: Tag ohne Uhrzeit speichern, bestehender Eintrag behält Uhrzeit, neuer erhält Standardzeit, kein Konflikt; zwei Nutzer.
- [x] 1.3 Migration `AddNutritionEntryTime` mit Feed-Einträgen (D4); Migrationstest mit `CreateEmptyDatabaseAsync` für alle vier Mahlzeiten und neuen Feed-Batch.
- [x] 1.4 `NutritionEntryResponse.LocalTime`, OpenAPI neu erzeugt; Controller-Test.
- [x] 1.5 MCP `log_food(time)`, `update_nutrition_entry(time)`, `apply_day_template` mit Standardzeiten, `localTime` in Ergebnissen, Skill-Tabelle `fitness-data-principles` (D6); `ConnectorFlowTests` mit zwei Nutzern, ungültiger Zeit und Vorlage.

## 2. App

- [x] 2.1 `NutritionTime`, Standardzeiten, `NutritionEntry.localTime` mit Codec; Unit-Tests für Codec und Standardzeiten.
- [x] 2.2 Erfassen setzt Uhrzeit (heute aktuelle Zeit, sonst Standard), Vorlage anwenden Standardzeit, Gericht für heute aktuelle Zeit (D5); ViewModel-Tests.
- [x] 2.3 Zeitwahl im Mengenschritt und im Bearbeiten-Sheet, Uhrzeit in der Eintragszeile; Widget-Tests inkl. Semantik und Golden bei Textgröße 1 und 2.
- [x] 2.4 Einmaliges Neuladen der Ernährungstage im Local-Store (D5); Test: Tage ohne wartende Änderung verworfen, Outbox und Tag mit wartender Änderung bleiben, Cursor zurückgesetzt, idempotent.

## 3. Abschluss

- [x] 3.1 `openspec validate add-nutrition-entry-time --strict`, betroffene .NET- und Flutter-Tests, `flutter analyze`, `dart format`, Komplexitätscheck; Goldens prüft der CI-Job `goldens`.
