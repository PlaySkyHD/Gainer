# Tasks

## 1. Werkzeughinweis im Review-Brief

- [x] 1.1 `tests/skills/test_review_brief.py`: Test `test_tooling_section_names_markdown_exception` ergänzen, der den Brief mit `brief(base, head, low)` erzeugt und im Abschnitt „Werkzeuge“ „Reine Markdown-Fragen“, „git grep“, `graphify query` und `graphify update .` prüft. Prüfung: Test zunächst rot.
- [x] 1.2 `.agents/skills/code-review/scripts/review_brief.py`, `tooling_section()`: graphify-Zeile um den Satz zur Markdown-Ausnahme ergänzen. Prüfung: Test aus 1.1 grün, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün, `python3 scripts/check_skill_layers.py` grün, `review_brief.py --base origin/main --head HEAD --level low` zeigt die Ausnahme unter „## Werkzeuge“, `git grep -n "graphify query" -- .agents ':!.agents/skills/graphify'` zeigt außer `retro/SKILL.md` keine Stelle ohne Ausnahme.
