## 1. Regeln

- [x] 1.1 In `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“, nach dem Punkt zu Fremdwerkzeugen den Punkt **Nachweis nach Merge** ergänzen; Prüfung: `grep -n "Nachweis nach Merge" .agents/skills/refinement-readiness.md` zeigt den Punkt direkt nach dem Fremdwerkzeug-Punkt.
- [x] 1.2 In `.agents/skills/pr-delivery/SKILL.md` nach Schritt 8 den neuen Schritt 9 zum Nachweis nach Merge einfügen und die Parent-Prüfung zu Schritt 10 machen; Prüfung: `grep -n "Nachweis nach Merge" .agents/skills/pr-delivery/SKILL.md` zeigt Schritt 9, die Nummerierung ist lückenlos.
- [x] 1.3 In `.agents/skills/merge-pull-request/SKILL.md` den Satz „Kein Deployment auslösen …“ um den Zusatz zum Nachweis nach Merge ergänzen; Prüfung: `git grep -n "Nachweis nach Merge" -- .agents` findet alle drei Dateien mit gleicher Bedeutung.
- [x] 1.4 Skill-Graph unverändert; Prüfung: `python3 scripts/check_skill_layers.py` grün und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## 2. Spec

- [x] 2.1 Change validieren; Prüfung: `tools/openspec/node_modules/.bin/openspec validate nachweis-nach-merge --strict` grün.
