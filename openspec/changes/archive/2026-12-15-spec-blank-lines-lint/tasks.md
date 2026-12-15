# Tasks

## 1. Lint-Prüfung

- [x] 1.1 Tests in `tests/skills/test_lint_script.py`: Überschrift direkt nach Szenariozeile ist Befund (Exit 1, Datei:Zeile, `Failed: spec-blank-lines`); Überschrift in Zeile 1, in einem Codeblock und nach Leerzeile bestehen; Dateien außerhalb von `openspec/specs/*/spec.md` werden nicht geprüft, auch verschachtelte `spec.md` darunter; Ausnahme der ersten Zeile auch nach einer Vordatei mit Textzeile am Ende; rot vor der Prüfung bzw. vor dem Fix.
- [x] 1.2 Funktion `spec_blank_lines` und Aufruf `check spec-blank-lines` in `scripts/lint.sh`; Tests grün.

## 2. Hauptspec und Regel

- [x] 2.1 Leerzeile vor `### Requirement: Prior-Datei ohne Shell-Ersetzung schreiben` in `openspec/specs/agent-workflows/spec.md`; awk-Suche über alle Hauptspecs ohne weiteren Treffer.
- [x] 2.2 `.agents/skills/batch-delivery.md`: Hinweis auf `spec-blank-lines` im Absatz zu `merge=union`.
- [x] 2.3 `scripts/lint.sh`, Skill-Tests mit Coverage, `check_skill_layers.py` und `openspec validate spec-blank-lines-lint --strict` grün.
