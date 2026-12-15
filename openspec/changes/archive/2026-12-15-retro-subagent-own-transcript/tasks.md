# Tasks

## 1. Regel und Vertrag

- [x] 1.1 `.agents/skills/retro/SKILL.md` Schritt 1: Regel für delegierte Subagents mit `grep -l`-Suche über `*/subagents/*.jsonl` und Einschränkungsfall.
- [x] 1.2 Modul-Docstring in `scripts/agent-usage.py` nennt den Einzeldatei-Aufruf für `subagents/agent-<id>.jsonl` mit Verweis auf retro Schritt 1.
- [x] 1.3 Test `test_single_subagent_transcript_counts_only_itself` in `tests/skills/test_agent_usage.py`: 1 Transkript, nur die Stunde des eigenen Subagents; grün.
- [x] 1.4 Gezielte Skill-Tests (`tests.skills.test_agent_usage`) mit Coverage, `scripts/lint.sh` und `openspec validate retro-subagent-own-transcript --strict` grün.
