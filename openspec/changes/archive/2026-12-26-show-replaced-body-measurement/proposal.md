# Proposal

## Why

Im Formular „Maße“ gehen Werte unbemerkt verloren (#1220, enthält #1221). Nimmt der Nutzer eine Eingabe beim Datumswechsel mit, ersetzt „Sichern“ den gespeicherten Wert des neuen Tages, ohne dass er je zu sehen war. Außerdem verwerfen Wischen und das X eine ungesicherte Eingabe sofort, während Zurück und Tippen auf den Hintergrund nachfragen.

## What Changes

- Ersetzt eine mitgenommene Eingabe einen anderen gespeicherten Wert des gewählten Tages, steht unter dem Feld „bisher 90 cm“. VoiceOver liest den Hinweis mit dem Feld. „Sichern“ fragt nicht nach.
- X und Wischen fragen bei ungesicherter Eingabe nach wie Zurück und Tippen auf den Hintergrund. Ohne Eingabe schließen alle vier Wege sofort.

Non-Goals: andere Sheets, eine Rückfrage beim Sichern, ein neuer Parameter an `showGainerSheet` (kommt mit #1216). Keine Breaking Changes. Security: keine Auswirkung, es geht nur um Anzeige und Schließen eines Formulars mit eigenen Daten. Zuordnung: private Kernjourney. Keine APIs, Datenmodelle, MCP-Tools oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `body-tracking`: neue Anforderung „Ersetzter Wert und Schließen im Formular für Körpermaße“.

## Impact

- `apps/mobile/lib/ui/features/body/measurements/body_measurements_draft.dart` und `body_measurements_sheet.dart`
- `apps/mobile/lib/ui/core/components/gainer_text_field_row.dart` (optionaler Hinweistext) und `gainer_sheet.dart` (X im Kopf)
- Kommentar in `apps/mobile/lib/ui/core/components/gainer_sheet_discard_guard.dart`
