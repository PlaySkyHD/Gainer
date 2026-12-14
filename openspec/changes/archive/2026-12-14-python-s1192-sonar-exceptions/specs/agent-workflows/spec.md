## ADDED Requirements

### Requirement: Ausnahmen der Python-Regel S1192 in der Agent-Instruction
Der Eintrag `python:S1192` in `.agents/instructions/agent-config.instructions.md` SHALL die Zählung je Datei und die Ausnahmen von SonarPython `StringLiteralDuplicationCheck` nennen: Dateien, deren Name mit `test` beginnt, Literale unter 5 Zeichen, Literale nur aus `[_\-a-zA-Z0-9]`, f-Strings, Docstrings sowie Format- und Farbmuster. Bestehende Konstanten SHALL deswegen nicht zurückgebaut werden müssen.

#### Scenario: Wort-Literal in Testdatei und Ref-Präfix in Skript
- **GIVEN** ein Agent oder Review-Bot prüft `tests/skills/test_watch_draft_template.py` mit dem Literal `"style"` dreimal und ein Skript unter `scripts/` mit `"refs/tags/"` dreimal (Fall aus #595)
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihr S1192-Eintrag die Ausnahmen so, dass `"style"` in der Testdatei kein Verstoß ist und `"refs/tags/"` im Skript einer bleibt
