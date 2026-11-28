# Tasks

## 1. App

- [x] 1.1 Zyklus keiner → primär → sekundär → keiner mit Höchstzahlen und Grund (`MuscleSelection.cycle`). Prüfung: `test/domain/training/muscle_roles_test.dart` grün.
- [x] 1.2 Chips im Übungseditor, gemeinsamer Zyklus mit der Körperkarte, Hinweis bei Höchstzahl, Auswahl-Sheet entfernt. Prüfung: `muscle_role_editor_test.dart`, `muscle_map_test.dart`, `muscle_ai_test.dart` grün, Golden `exercise_editor_muscles` neu, `exercise_editor_warmup` aktualisiert.

## 2. Katalog

- [x] 2.1 „Butterfly (Maschine)“ ohne sekundäre Muskeln, Katalogversion `2026.11.1`, Migration `CorrectButterflyMuscles`. Prüfung: `ExerciseCatalogSnapshotTests` und `ModelSnapshotTests` grün, `ExerciseCatalogPersistenceTests` in der CI grün.

## 3. Spec

- [x] 3.1 `openspec validate --specs --strict` grün.
