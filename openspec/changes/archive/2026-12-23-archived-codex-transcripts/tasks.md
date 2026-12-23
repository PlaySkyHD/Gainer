# Tasks

## 1. Beide Ordner nennen

- [x] 1.1 `.agents/skills/retro/SKILL.md` Schritt 1: beide Ordner, Abgleich mit der Zahl der Codex-Tasks (plus eins, wenn der Thread selbst in Codex lief) und Bericht einer Lücke. Prüfung: `git grep -n archived_sessions -- .agents/skills/retro/SKILL.md` trifft, `python3 scripts/check_skill_layers.py` grün.
- [x] 1.2 Kopfkommentar von `scripts/agent-usage.py`: Ordner archivierter Transkripte ergänzen. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_agent_usage*.py'` grün; `python3 -I scripts/agent-usage.py <datei aus archived_sessions>` endet mit Exit 0 und Provider `codex`.

## 2. Prüfungen

- [x] 2.1 `scripts/lint.sh` und `openspec validate archived-codex-transcripts --strict` grün.
