## 1. Regeln

- [x] 1.1 In `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“, nach dem Punkt zu Fremdwerkzeugen den Punkt **Nachweis nach Merge** ergänzen; Prüfung: `grep -n "Nachweis nach Merge" .agents/skills/refinement-readiness.md` zeigt den Punkt direkt nach dem Fremdwerkzeug-Punkt.
- [x] 1.2 In `.agents/skills/pr-delivery/SKILL.md` nach Schritt 8 den neuen Schritt 9 zum Nachweis nach Merge einfügen und die Parent-Prüfung zu Schritt 10 machen; Prüfung: `grep -n "Nachweis nach Merge" .agents/skills/pr-delivery/SKILL.md` zeigt Schritt 9, die Nummerierung ist lückenlos.
- [x] 1.3 In `.agents/skills/merge-pull-request/SKILL.md` den Satz „Kein Deployment auslösen …“ um den Zusatz zum Nachweis nach Merge ergänzen; Prüfung: `git grep -n "Nachweis nach Merge" -- .agents` findet alle drei Dateien mit gleicher Bedeutung.
- [x] 1.4 In `.agents/skills/pr-delivery/SKILL.md` Schritt 9 den Fehlschlag präzisieren (geschlossenes Issue bleibt unverändert, Fehlschlag in Kommentar und Laufdatensatz) und in `.agents/skills/issue-lifecycle.md` in der Done-Zeile darauf verweisen; Prüfung: `grep -n "Nachweis nach Merge" .agents/skills/issue-lifecycle.md` zeigt den Verweis auf pr-delivery Schritt 9.
- [x] 1.5 In `.agents/skills/deliver-issue/SKILL.md` Schritt 5 Auftrag und Bericht zum Nachweis nach Merge ergänzen; Prüfung: `grep -n "Nachweis nach Merge" .agents/skills/deliver-issue/SKILL.md` zeigt Run-URL, `merged`/`blocked` und kein `delivered`.
- [x] 1.6 Nachweis auf Prüfungen begrenzen (`merge-pull-request`, `pr-delivery` Schritt 9, `refinement-readiness.md`) und nach Fehlschlag Schritt 10 überspringen; Prüfung: `grep -n "gesonderten Auftrag" .agents/skills/merge-pull-request/SKILL.md .agents/skills/refinement-readiness.md` und `grep -n "Schritt 10 nicht ausführen" .agents/skills/pr-delivery/SKILL.md` finden die Stellen.
- [x] 1.7 Nicht ausführbaren deployenden Nachweis als Fehlschlag behandeln (`pr-delivery` Schritt 9) und den Auftrag in `deliver-issue` Schritt 5 auf prüfende Nachweise begrenzen; Prüfung: `grep -n "zählt als Fehlschlag" .agents/skills/pr-delivery/SKILL.md` und `grep -n "nur prüfender" .agents/skills/deliver-issue/SKILL.md` finden die Stellen.
- [x] 1.8 Skill-Graph unverändert; Prüfung: `python3 scripts/check_skill_layers.py` grün und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## 2. Spec

- [x] 2.1 Change validieren; Prüfung: `tools/openspec/node_modules/.bin/openspec validate nachweis-nach-merge --strict` grün.
