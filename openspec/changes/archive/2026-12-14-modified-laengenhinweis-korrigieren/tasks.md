# Tasks

## 1. Skills

- [x] 1.1 In `.agents/skills/implement-issue/SKILL.md` Schritt 2 den Satz „Die Change-Validierung prüft die Länge von MODIFIED-Anforderungen nicht.“ streichen; 500-Zeichen-Regel und ADDED-Pflicht bleiben. Prüfung: `git grep -n "unter 500 Zeichen" -- .agents/skills/implement-issue/SKILL.md` trifft Schritt 2.
- [x] 1.2 In `.agents/skills/openspec-archive-change/SKILL.md` den Satz „The change validation does not fully check MODIFIED requirements (e.g. their length), and CI runs this check too.“ durch „The change validation does not validate the main specs as they are after the sync, and CI runs this check too.“ ersetzen. Prüfung: Der Schritt verlangt weiter `openspec validate --specs --strict`.
- [x] 1.3 In `.github/workflows/ci.yml` den Kommentar vor „Validate merged OpenSpec specs“ auf „The change validation does not validate the main specs as they are after the sync, so the merged specs are validated.“ umstellen; Schritt unverändert. Prüfung: `git grep -n -i -E "fully check MODIFIED|their length" -- .github .agents openspec/specs` findet nichts; den Workflow belegt der CI-Job `lint` am PR-Head.

## 2. Prüfungen

- [x] 2.1 `git grep -n -i -E "MODIFIED-Anforderungen nicht|e\.g\. their length" -- .agents` findet nichts.
- [x] 2.2 `tools/openspec/node_modules/.bin/openspec validate modified-laengenhinweis-korrigieren --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive modified-laengenhinweis-korrigieren -y`, danach `openspec validate --specs --strict`; anschließend findet derselbe `git grep` auch unter `openspec/specs` nichts.
