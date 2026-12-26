# Tasks

## 1. Ergebnisse einer Testklasse lesen

- [x] 1.1 `tests/skills/test_ci_test_results.py` anlegen: bestandene, gescheiterte, übersprungene und fehlende Ergebnisse, datengetriebene und geschachtelte Tests, doppelter Klassenname, fremder Head, abgelaufenes Artefakt, DOCTYPE. Prüfung: Ohne das Skript scheitert das Testmodul.
- [x] 1.2 `scripts/ci_test_results.py` anlegen. Prüfung: `python3 -m unittest tests.skills.test_ci_test_results` ist grün; `python3 scripts/ci_test_results.py 1282 NutritionApiControllerTests` meldet `7 of 7 results Passed` mit Exit 0, `OpenAiLiveEvalTests` endet mit Exit 1, PR 1 mit Exit 2.

## 2. Regel ergänzen

- [x] 2.1 `.agents/skills/pr-delivery/SKILL.md`: Frontmatter und Schritt 4 ergänzen, dann `python3 scripts/check_skill_layers.py --write-registry`. Prüfung: `python3 scripts/check_skill_layers.py` ist grün, `git grep -n 'ci_test_results.py' -- .agents/skills/pr-delivery/SKILL.md` zeigt Frontmatter und Schritt 4.

## 3. Abschluss

- [x] 3.1 Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`), `scripts/lint.sh` und `tools/openspec/openspec.sh validate read-ci-test-class-results --strict` melden keinen Befund aus dieser Änderung.
