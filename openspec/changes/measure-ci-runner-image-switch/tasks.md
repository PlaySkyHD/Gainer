# Tasks

## 1. Regel

- [x] 1.1 `refinement-readiness.md`: Fall des Image-Wechsels nach der Grundregel einfügen. Prüfung: `git grep -c -F 'Wechselt die Lösung per' -- .agents/skills/refinement-readiness.md` und `git grep -c -F 'ein Kontrolllauf ohne sie, auf derselben Image-Version' -- .agents/skills/refinement-readiness.md` liefern je `1`.
- [x] 1.2 Delta für `agent-workflows` mit allen bisherigen und zwei neuen Szenarien; Bedingungen von Regel und Spec nebeneinandergelegt. Prüfung: `openspec validate measure-ci-runner-image-switch --strict` ist grün.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `scripts/lint.sh` ohne neue Befunde. Kein neuer Test: Wortlaut von Skills und Specs belegt `git grep` (`testing.instructions.md`).
