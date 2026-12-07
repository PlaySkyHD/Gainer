# Tasks

## 1. Hook-Hinweis und Test

- [x] 1.1 `tests/skills/test_graphify_session_start.py`: Test ergänzen, dass die Erfolgsmeldung „Code-Navigation“ und „git grep“ enthält und die Warnmeldung keinen der beiden Begriffe enthält. Prüfung: Test zunächst rot.
- [x] 1.2 `.agents/hooks/graphify_session_start.py`, `report()`: Erfolgssatz durch „Zur Code-Navigation graphify query verwenden; Markdown wie Skills, Regeln und Specs enthält der Graph nicht, dort direkt git grep.“ ersetzen. Prüfung: Test aus 1.1 grün, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## 2. Regel in CLAUDE.md

- [x] 2.1 `CLAUDE.md`, Abschnitt „graphify“: direkt nach der Regel „When graphify-out/graph.json exists, run `graphify query` …“ die Zeile zur Markdown-Ausnahme einfügen, bestehende Regel unverändert. Prüfung: `git grep -n "code-only (AST) and has no Markdown nodes" -- CLAUDE.md` trifft die Zeile direkt nach der Regel, `git diff origin/main -- CLAUDE.md` zeigt nur die eingefügte Zeile, `python3 scripts/check_skill_layers.py` grün.
