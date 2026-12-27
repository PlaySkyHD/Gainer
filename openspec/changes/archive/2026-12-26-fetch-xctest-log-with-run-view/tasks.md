# Tasks

## 1. Skill

- [x] 1.1 `.agents/skills/pr-delivery/SKILL.md` Schritt 5: Logabruf durch `gh run view --repo <repo> --job <job-id> --log > <log>` mit dem Hinweis auf das Ende des ganzen Laufs ersetzen. Prüfung: `git grep -n 'actions/jobs/<job-id>/logs' -- .agents` endet mit Exit 1, gegen `origin/main` vor dem Merge trifft derselbe Befehl Schritt 5; `git grep -c 'gh run view --repo <repo> --job <job-id> --log > <log>' -- .agents/skills/pr-delivery/SKILL.md` liefert `1`.

## 2. Prüfungen

- [x] 2.1 Der neue Befehl endet an den Jobs 160402635704 und 160408182348 mit Exit 0 und nicht leerer Datei, an einer unbekannten Job-ID mit Exit ungleich 0 oder leerer Datei.
- [x] 2.2 `tools/openspec/openspec.sh validate fetch-xctest-log-with-run-view --strict` und `python3 scripts/check_skill_layers.py` sind grün.
