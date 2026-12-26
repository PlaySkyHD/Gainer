# Tasks

## 1. Regel ändern

- [x] 1.1 In `.agents/skills/refinement-readiness.md` die Klammer mit `wc -m` durch den neuen Befehl ersetzen. Prüfung: `git grep -c -F 'encode("utf-16-le")' -- .agents/skills/refinement-readiness.md` ergibt `1`; `` git grep -n -F '(etwa `wc -m`)' -- .agents `` endet mit Exit 1.

## 2. Prüfungen

- [x] 2.1 Der aus der geänderten Datei kopierte Befehl liefert für `Es SHALL prüfen 🟡.` mit `LC_ALL=C` und mit `LC_ALL=C.UTF-8` jeweils `19`.
- [x] 2.2 `openspec validate count-spec-length-like-cli --strict` und `python3 scripts/check_skill_layers.py` sind grün; `git diff --name-only origin/main` nennt nur `refinement-readiness.md` und `openspec/`.
