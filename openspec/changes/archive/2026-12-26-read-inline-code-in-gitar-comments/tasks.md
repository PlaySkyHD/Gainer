# Tasks

## 1. Inline-Code als Text lesen

- [x] 1.1 `tests/skills/test_pr_wait.py` um `test_a_tag_in_inline_code_is_text` und `test_code_spans_change_no_tag_outside_inline_code` ergänzen. Prüfung: Ohne die Änderung am Skript scheitern beide.
- [x] 1.2 `scripts/pr_wait.py`: `escape_line` und `escape_code_spans` ergänzen und in `parse_sections` verwenden. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` ist grün; ohne die Ausnahme für Zeilen mit Tag am Anfang scheitert `test_code_spans_change_no_tag_outside_inline_code`.

## 2. Abschluss

- [x] 2.1 Skill-Tests, `scripts/lint.sh` und `tools/openspec/openspec.sh validate read-inline-code-in-gitar-comments --strict` melden keinen Befund aus dieser Änderung.
