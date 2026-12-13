# Tasks

## 1. Regel

- [x] 1.1 In `.agents/instructions/mobile.instructions.md`, Abschnitt „Oberfläche“, direkt nach „Nichts anbieten, …“ den Regelpunkt aus #810 einfügen (UTF-16 gegen Grapheme, `text.trim().length` bzw. `text.length`, wenn weder App noch Server trimmen, nie kürzen, kein eigener Formatter, Ausnahme per Spec mit `Utf16LengthLimitingFormatter`, PR #808 und #906); Prüfung: `git grep -n "Utf16LengthLimitingFormatter" -- .agents/instructions/mobile.instructions.md` trifft genau im Abschnitt „Oberfläche“, `.claude/rules/mobile.md` bleibt Symlink
- [x] 1.2 Genannte Namen existieren; Prüfung: `git grep -n "class Utf16LengthLimitingFormatter\|void _apply" -- apps/mobile/lib` trifft `share_link_sheet.dart` und `dictation_controller.dart`, `FeedbackScreen` in `feedback_screen.dart`

## 2. Prüfungen

- [x] 2.1 `openspec validate mobile-utf16-server-limits --strict` mit der gepinnten CLI unter `tools/openspec` grün; Anforderungstext ohne Szenarien unter 500 Zeichen
- [x] 2.2 `python3 scripts/check_skill_layers.py` grün (keine Skill-Änderung)

## Workflow follow-up

- Archivieren mit `openspec archive mobile-utf16-server-limits -y`, danach `openspec validate --specs --strict`.
