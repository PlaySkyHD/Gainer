# Proposal

## Why

In #755 (PR #762) hängt die Lage der Streifenbeschriftung im Wochenrückschau-Sheet von der gemessenen Textbreite ab (links ab 390 pt Bildschirm, sonst darüber). Die Widget-Tests liefen mit der Testschrift, in der „Training“ 96 pt breit ist, und prüften so nur den gestapelten Pfad; das fiel erst im Code-Review auf. Der Nachtest lud Geist mit einem eigenen `FontLoader`, statt den vorhandenen Helfer `loadGainerFonts()` zu nutzen. Dadurch liefen alle folgenden Tests derselben Datei unbeabsichtigt mit Geist. `mobile.instructions.md` nennt weder die Falle noch den Helfer (#763).

## What Changes

- `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“: neue Regel zu breitenabhängigen Layouts mit echter Schrift über `loadGainerFonts()` in `setUpAll`, ohne eigenen `FontLoader`, mit eigener Datei für Tests mit echter Schrift. Die Stapel-Regel im Abschnitt „Oberfläche“ bleibt unverändert.
- Der Test „390-pt-Telefon mit Geist …“ zieht aus `week_review_visual_widget_test.dart` in die neue Datei `week_review_real_font_test.dart` mit `setUpAll(loadGainerFonts)`. Eigener `FontLoader` und `File`-Zugriff entfallen.
- Fixture und Aufbau des Sheets (`_input`, `_pumpSheet`) wandern nach `week_review_test_support.dart`, damit beide Dateien sie teilen.
- `week_review_visual_widget_test.dart` läuft wieder vollständig mit der Testschrift und prüft dort ausdrücklich den gestapelten Pfad bei 374 pt Sheetbreite.

Non-Goals: `screenshot_harness.dart` und `ui_design_preview_test.dart`, andere Testdateien mit dem Helfer, eine Lint-Regel gegen `FontLoader` in Tests. Kein Produktcode, keine Goldens. Security: keine Secrets, Tokens oder Fitnessdaten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Breitenabhängige Layouts mit echter Schrift testen“.

## Impact

- `.agents/instructions/mobile.instructions.md`
- `apps/mobile/test/ui/week_review/week_review_visual_widget_test.dart`, `week_review_real_font_test.dart` (neu), `week_review_test_support.dart`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
