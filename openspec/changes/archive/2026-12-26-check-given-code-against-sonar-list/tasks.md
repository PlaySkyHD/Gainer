# Tasks

## 1. Regeln

- [x] 1.1 `agent-config.instructions.md`: Eintrag zu S8786/S6019 um Lookaround, offenen Quantor am Anfang und `split` ergänzen. Prüfung: `git grep -n -F 'ein Lookaround trennt sie nicht'` und `git grep -n -F 'an ihren Läufen zerlegen'` treffen in der Datei nur diesen Eintrag; `git grep -n 'def escape_line' -- scripts/pr_wait.py` trifft.
- [x] 1.2 `refinement-readiness.md`: Abgleich fertig vorgegebenen Codes mit der Sonar-Liste vor `ready`. Prüfung: `git grep -n -F 'fertigen Python- oder Shell-Code'` trifft in der Datei nur den Punkt „Geordnete Umsetzungsschritte“.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `openspec validate check-given-code-against-sonar-list --strict` ohne neue Befunde. Kein neuer Test: Wortlaut von Skills und Instructions belegt `git grep` (`testing.instructions.md`).
