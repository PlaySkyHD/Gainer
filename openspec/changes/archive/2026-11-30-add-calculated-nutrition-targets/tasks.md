# Tasks

## 1. Backend

- [x] 1.1 `NutritionTargetOrigin.Calculated`, Felder `BodyGoalId` und `Derivation`, Regeln je Herkunft in `NutritionTargetVersionDraft`. Prüfung: `SmartNutritionDomainTests`, `TrainingRestDayNutritionDomainTests` grün.
- [x] 1.2 Spalten, Check-Constraints und Migration `AddCalculatedNutritionTargets`, danach `dotnet format`. Prüfung: `ModelSnapshotTests`, `PostgreSqlMigrationTests` grün.
- [x] 1.3 Handler (`Matches`, `Apply`, `CreateVersion`), Snapshots, Sync-Payload. Prüfung: `NutritionSyncPersistenceTests`, `SmartNutritionPersistenceTests` grün.
- [x] 1.4 API-Antwort additiv, OpenAPI neu erzeugt.
- [x] 1.5 MCP `get_nutrition_targets` und Skill. Prüfung: `ConnectorFlowTests` grün.

## 2. App

- [x] 2.1 Modell, Prüfung je Herkunft und Codec. Prüfung: `nutrition_test.dart`, `sync_payload_codec_test.dart` grün.
- [x] 2.2 `saveCalculatedTargets` und `saveTargets` macht manuell. Prüfung: `nutrition_day_targets_test.dart` grün.
- [x] 2.3 Zeile „Berechnet“ in der Zielanzeige und Hinweis im Editor. Prüfung: `nutrition_targets_templates_test.dart` grün.

## 3. Spec

- [x] 3.1 `openspec validate --specs --strict` grün.
