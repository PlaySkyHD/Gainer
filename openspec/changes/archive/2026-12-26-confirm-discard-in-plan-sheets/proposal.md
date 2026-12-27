# Proposal

## Why

In den Sheets „Cardio-Block“ und „Planeintrag“ des Planeditors verwirft das X geänderte Eingaben ohne Rückfrage, während Tippen auf den Hintergrund und Zurück nachfragen. Umgekehrt fragen Hintergrund und Zurück bei einem neuen Cardio-Block auch dann, wenn der Nutzer nichts geändert hat (#1281).

## What Changes

- Das X beider Sheets fragt bei Änderungen „Änderungen verwerfen?“, genau wie Hintergrund und Zurück. Ohne Änderung schließt es sofort.
- Ein neuer Cardio-Block gilt erst als geändert, wenn er vom Stand beim Öffnen abweicht. Unveränderte Vorgaben schließen ohne Rückfrage, und der Plan bekommt keinen Block.
- „Fertig“, „Superset lösen“ und „Entfernen“ schließen weiter ohne Rückfrage.

Non-Goals: neue Wischgesten, das Formular „Maße“ (#1220), andere Sheets, die Rückfrage beim Verlassen des Planeditors. Keine Breaking Changes. Security: keine Auswirkung, weil sich nur das Schließen zweier Sheets in der App ändert; Daten, Sync und Tools bleiben gleich. Zuordnung: Journey „Trainingsplan bearbeiten“; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `training-plans`: neue Anforderung „Rückfrage in den Sheets des Planeditors“.

## Impact

- `apps/mobile/lib/ui/features/training/cardio_block_sheet.dart`
- `apps/mobile/lib/ui/features/training/plan_entry_editor_sheet.dart`
- `apps/mobile/test/ui/training/training_interaction_feedback_test.dart`
- `openspec/specs/training-plans/spec.md` (beim Archivieren)
