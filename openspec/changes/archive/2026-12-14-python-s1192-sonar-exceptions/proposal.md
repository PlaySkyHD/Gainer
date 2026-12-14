# Proposal

## Why

In PR #870 (#848) meldete Gitar am Head `2d82bc62` „String literal "style" appears three times (python:S1192)“ in `tests/skills/test_watch_draft_template.py` und berief sich auf `.agents/instructions/agent-config.instructions.md`. Der Fix kostete einen Commit, einen CI- und Sonar-Lauf und eine dritte Review-Runde (#872). Sonar hätte den Fund nicht gemeldet: SonarPython `StringLiteralDuplicationCheck` überspringt Dateien, deren Name mit `test` beginnt, Literale unter 5 Zeichen, reine Wort-Literale aus `[_\-a-zA-Z0-9]`, f-Strings, Docstrings sowie Format- und Farbmuster. Die Instruction nennt diese Ausnahmen nicht, deshalb wenden Agents und Gitar die Regel zu weit an.

## What Changes

- `.agents/instructions/agent-config.instructions.md`: Der Eintrag `python:S1192` nennt die Zählung je Datei und die Ausnahmen der Sonar-Regel (Testdateien nach Dateiname, Literale unter 5 Zeichen, reine Wort-Literale, f-Strings, Docstrings, Format- und Farbmuster) mit Quelle.
- Spec `agent-workflows`: neue Anforderung „Ausnahmen der Python-Regel S1192 in der Agent-Instruction“ mit Szenario Testdatei/Wort-Literal gegen Skript/`"refs/tags/"`. Die bestehende Anforderung „Python-Sonar-Regeln für Agent-Skripte“ bleibt unverändert, weil ihr Text bereits 497 Zeichen hat.

Non-Goals: kein Umbau bestehender Python-Dateien (vorhandene Konstanten wie `STYLE` bleiben), keine Änderung am Sonar-Profil, keine Gitar-Konfiguration, keine lokale S1192-Prüfung für Python, Dart-Regel (#923) und Shell-Regeln (#797) unberührt. MCP-Skills unter `src/Gainer.Api/Mcp/Skills` bleiben unverändert, kein Verhalten ändert sich.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: neue Anforderung zu den Ausnahmen von `python:S1192` in der Agent-Instruction.

## Impact

Nur Agent-Instruction und Spec. Keine APIs, Datenmodelle, App- oder Backend-Komponenten betroffen; Phase: Agent-Workflow, keine Kernjourney.
