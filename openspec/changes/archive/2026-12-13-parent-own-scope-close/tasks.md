# Tasks

## 1. Regeln

- [x] 1.1 `.agents/skills/issue-lifecycle.md`, Absatz „Batch-Einstiege …“: nach „Ein fertiges Kind schließt den Parent nicht automatisch; der Parent braucht seine eigenen erfüllten Kriterien.“ den Satz zum Parent mit eigenem Lieferumfang einfügen; Prüfung: `git grep -n 'eigenem Lieferumfang' -- .agents/skills/issue-lifecycle.md` hat einen Treffer
- [x] 1.2 `.agents/skills/complete-parent-issue/SKILL.md` Schritt 2: „Offene Kinder und unerfüllte Voraussetzungen verhindern Abschluss.“ durch die Scope-Einschränkung mit Verweis auf den Issue-Lifecycle ersetzen; Prüfung: `git grep -n 'eigenem Lieferumfang'` trifft die Datei, der alte Satz hat keinen Treffer mehr

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py` grün; `git diff --quiet origin/main -- .agents/skills/create-pull-request/SKILL.md` (unverändert)
- [x] 2.2 Skill-Tests `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `tools/openspec/node_modules/.bin/openspec validate parent-own-scope-close --strict` grün
