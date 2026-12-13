# Proposal

## Why

Flutters `maxLength` zählt Grapheme, der Server prüft mit `string.Length` UTF-16-Einheiten. In PR #808 (Feedback) ergab das bei Emojis `400 feedback_invalid` und acht Review-Runden; in PR #906 (Teilen-Anzeigename) entstand erneut ein eigener kürzender Formatter mit IME-Nacharbeit. Die Mobile-Instructions sagen nicht, wie die App eine Servergrenze abbildet (#810).

## What Changes

- `.agents/instructions/mobile.instructions.md`, Abschnitt „Oberfläche“: neuer Punkt direkt nach „Nichts anbieten, …“. Er verbietet `maxLength` für Servergrenzen in UTF-16, verlangt Zähler und Sendesperre mit `text.trim().length` (`text.length`, wenn weder App noch Server trimmen), verbietet das Kürzen getippten Texts und eigene kürzende Formatter und lässt `Utf16LengthLimitingFormatter` nur zu, wenn eine Spec ein Feld verlangt, das nicht mehr annimmt.
- `agent-workflows`: neue ADDED-Anforderung „Mobile-Instructions: Servergrenzen in UTF-16“ mit Szenarien.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung an die Mobile-Instructions zu Servergrenzen in UTF-16.

## Impact

- Betroffen: nur `.agents/instructions/mobile.instructions.md` (über den Symlink `.claude/rules/mobile.md` auch für Claude) und die Spec `agent-workflows`. Keine APIs, Datenmodelle oder Backend-Komponenten, keine Produktfunktion (Agent-Umgebung, keine Kernjourney).
- Security und Datenschutz: keine Auswirkung, keine MCP-Skills betroffen. Breaking Changes: keine.
- Non-Goals: Codekorrekturen an `muscle_ai_sheet.dart` und `cardio_block_sheet.dart` (#918), Verschieben des Formatters nach `lib/ui/core`.
