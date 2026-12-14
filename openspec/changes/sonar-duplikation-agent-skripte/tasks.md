## 1. Instruction ergänzen

- [x] 1.1 Sonar-Liste in `.agents/instructions/agent-config.instructions.md` hinter `python:S5906` um `python:S5754`, `python:S6395` und `python:S5899` je mit Abhilfe ergänzen; Prüfung: `git grep -n 'python:S5754\|python:S6395\|python:S5899' -- .agents/instructions/agent-config.instructions.md` liefert drei Treffer in der Liste, `git grep -n 'S5899\|S5754\|S6395' -- .agents` trifft nur diese Datei
- [x] 1.2 Punkt „Sonar-Gate“ um die 3-%-Duplikationsgrenze und die Abhilfe Import statt Kopie ergänzen; Prüfung: `git grep -n '3 % Duplikation' -- .agents/instructions/agent-config.instructions.md` trifft den Punkt „Sonar-Gate“, der `scripts/release_guard.py` nennt
- [x] 1.3 Vorbilder auf `main` belegen; Prüfung: `git grep -n 'class Parser' origin/main -- .agents/skills/leaving-pr-comments/scripts/reply_review_comment.py`, `git grep -n 'def logged_calls' origin/main -- tests/skills/test_githooks.py`, `git grep -n 'sys.path.insert' origin/main -- scripts/release_guard.py` und `git grep -n '^REPO = ' origin/main -- .agents/skills/leaving-pr-comments/scripts/reply_review_comment.py`, `git grep -n 'parents\[4\]' origin/main -- .agents/skills/leaving-pr-comments/scripts/reply_review_comment.py` liefern je einen Treffer

## 2. Prüfung

- [x] 2.1 Change und Skill-Konfiguration bleiben gültig; Prüfung: `openspec validate sonar-duplikation-agent-skripte --strict`, `python3 scripts/check_skill_layers.py` und `git diff --check` grün
