## 1. Skript

- [x] 1.1 `.agents/skills/refinement/scripts/publish_issue_body.py` gemäß design.md anlegen (Lesen, Konfliktprüfung nach `rstrip()`, PATCH, Rücklesen, JSON, Exit 0/1/2, `--dry-run`); Prüfung: `python3 -m unittest tests.skills.test_publish_issue_body` grün
- [x] 1.2 Tests `tests/skills/test_publish_issue_body.py` mit gefälschtem Transport: Konflikt ohne PATCH (Exit 2), nur Zeilenumbruch verschieden vor und nach dem Schreiben, `updated`, `unchanged` ohne PATCH, `mismatch` (Exit 1), `dry-run`, ungültiges `--repo`; Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün
- [x] 1.3 Pfade von `--body-file` und `--base-body-file` auf Arbeitsverzeichnis oder Temp-Verzeichnis begrenzen (Sonar S8707); Prüfung: Test mit Pfad außerhalb ergibt Exit 1 ohne API-Aufruf (`test_file_outside_working_and_temp_directories_is_rejected`)

## 2. Skill und Registry

- [x] 2.1 `refinement`-Frontmatter `direct_scripts` um das Skript ergänzen und Schritt 7 in `.agents/skills/refinement/SKILL.md` auf das Skript verweisen (`conflict` = neu lesen und einarbeiten); Prüfung: `python3 scripts/check_skill_layers.py --write-registry` und danach `python3 scripts/check_skill_layers.py` grün, `layers.json` nennt das Skript bei `refinement`

## 3. Prüfung

- [x] 3.1 Change validieren; Prüfung: `openspec validate refinement-issue-body-veroeffentlichen --strict` grün
