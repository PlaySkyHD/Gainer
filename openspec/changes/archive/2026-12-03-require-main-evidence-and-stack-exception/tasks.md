## 1. Regeln
- [x] 1.1 `.agents/skills/retro/SKILL.md`: Schritt 4 um die Prüfung gegen `origin/main` samt Abschnitt **Abhängigkeit** und nativem `blocked-by` ergänzen; **Abhängigkeit** als optionalen Body-Abschnitt nennen; `link-issue-relations` in `direct_skills`.
- [x] 1.2 `.agents/skills/refine-issue/SKILL.md`: Nachweis genannter Typen, Member und Pfade auf `origin/main`, sonst `blocked-by-dependency`.
- [x] 1.3 `.agents/skills/deliver-issues/SKILL.md`: Stapelausnahme mit allen Bedingungen nach dem Verbot.
- [x] 1.4 `.agents/skills/create-pull-request/SKILL.md`: Verweis auf die Ausnahme hinter dem `gh pr create`-Befehl.

## 2. Validierung
- [x] 2.1 `python3 scripts/check_skill_layers.py --write-registry`, danach `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.2 `openspec validate require-main-evidence-and-stack-exception --strict` grün; nach dem Archivieren `openspec validate --specs --strict` grün.
