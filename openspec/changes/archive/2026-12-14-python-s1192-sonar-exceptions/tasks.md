# Tasks

## 1. Agent-Instruction

- [x] 1.1 In `.agents/instructions/agent-config.instructions.md` den Eintrag `python:S1192` durch den Text aus dem Refinement von #872 ersetzen (je Datei, ab 5 Zeichen, nicht nur Buchstaben, Ziffern, `_` und `-`, ohne f-Strings, Docstrings, Format- und Farbmuster, keine Dateien mit Name ab `test`, Quelle SonarPython `StringLiteralDuplicationCheck`); Prüfung: `grep -n 'python:S1192' .agents/instructions/agent-config.instructions.md` zeigt genau eine Zeile mit „in einer Datei“, „ab 5 Zeichen“, `_` und `-`, „f-Strings“, „Docstrings“ und „Name mit `test` beginnt“.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate python-s1192-sonar-exceptions --strict`, `python3 scripts/check_skill_layers.py` und die Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive python-s1192-sonar-exceptions -y`, danach `openspec validate --specs --strict`.
