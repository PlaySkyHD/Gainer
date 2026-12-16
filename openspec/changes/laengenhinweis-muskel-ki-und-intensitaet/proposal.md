# Proposal

## Why

Die eigene Antwort im Sheet „Muskeln mit KI“ (Grenze 300) und der Intensitätshinweis eines Cardio-Blocks (Grenze 200) begrenzen eine Servergrenze mit `maxLength`. Flutter zählt dort Grapheme, der Server UTF-16-Einheiten; ein Emoji zählt in der App 1, auf dem Server 2. Eine Antwort aus 299 Buchstaben plus Emoji führt so zu `400 invalid_turn`, und eingefügter oder diktierter Text wird ohne Hinweis gekürzt (#918, Regel aus #810 in `mobile.instructions.md`).

## What Changes

- Beide Felder verlieren `maxLength`; nichts wird gekürzt.
- Gezählt wird wie auf dem Server: `text.trim().length` in UTF-16-Einheiten.
- Neues gemeinsames Hinweis-Widget unter dem Feld: unter 80 % der Grenze unsichtbar, ab 80 % „245 / 300“ als Bildunterschrift in Sekundärfarbe, über der Grenze rot „312 / 300, bitte kürzen“. VoiceOver liest „… von … Zeichen“. Kein Bedienelement.
- Muskel-KI: Über der Grenze sind „Antworten“ und das Senden per Eingabetaste gesperrt; das Antwortfeld wächst bis vier Zeilen, die Eingabetaste sendet weiterhin.
- Cardio-Block: Über der Grenze ist „Fertig“ gesperrt; Abbrechen und Wegwischen bleiben wie bisher.
- Keine Breaking Changes, keine API-, Datenmodell- oder Backend-Änderung.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: neue Anforderung zur eigenen Antwort an der Servergrenze im KI-Dialog.
- `training-plans`: neue Anforderung zum Intensitätshinweis eines Cardio-Blocks an der Grenze.

## Impact

- App: `muscle_ai_sheet.dart`, `cardio_block_sheet.dart`, neues Widget in `ui/core/components/` mit Export in `components.dart`, Widget-Tests unter `test/ui/training/`.
- Server, API, MCP-Tools, gespeicherte Daten: unverändert.
- Security/Datenschutz: keine Auswirkung; es werden weniger fehlerhafte Anfragen gesendet.
- Non-Goals: Teilen-Anzeigename (`Utf16LengthLimitingFormatter`, laut Spec `sharing` gewollt), Feedback-Zähler, `workout_text_sheet.dart`, Server.
- Phase: private Kernjourney (Training und Übungskatalog).
