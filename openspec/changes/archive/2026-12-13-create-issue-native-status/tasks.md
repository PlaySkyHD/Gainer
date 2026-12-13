# Tasks

## 1. Skill und Registry

- [x] 1.1 Rot belegen: `git grep -n 'read_issue.py' -- .agents/skills/create-issue/SKILL.md` ohne Treffer; `gh issue view 960 --json projectItems` liefert `[]`, `read_issue.py 960` den Status `In progress`
- [x] 1.2 In `.agents/skills/create-issue/SKILL.md` den Satz „Nativen status aus der Antwort liefern; …“ durch den Lesebefehl über `read_issue.py` (Feld `status`), die Warnung vor `projectItems` und die Rückgabe bei `null` ersetzen; Prüfung: `git grep -n 'read_issue.py\|projectItems' -- .agents/skills/create-issue/SKILL.md` trifft beide
- [x] 1.3 Frontmatter `direct_scripts: [".agents/skills/read-issue/scripts/read_issue.py"]` setzen und `python3 scripts/check_skill_layers.py --write-registry` ausführen; Prüfung: `python3 scripts/check_skill_layers.py` grün, `layers.json` führt das Skript bei `create-issue`

## 2. Prüfungen

- [x] 2.1 `git grep -n projectItems -- .agents` zeigt keine Anleitung, die `projectItems` als Status nutzt
- [x] 2.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün
- [x] 2.3 `scripts/lint.sh` grün; `openspec validate create-issue-native-status --strict` grün
