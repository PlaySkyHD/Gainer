# Tasks

## 1. refinement-readiness

- [x] 1.1 In `.agents/skills/refinement-readiness.md`, Punkt zum Fremdwerkzeug-Verhalten, nach dem Satz zum Dart-Analyzer den Satz zur lokalen Sonar-Nachbildung anfügen (Abruf `api/issues/search` mit `componentKeys=<key>:<pfad>`, Keys `playskyhd_gainer_backend` und `playskyhd_gainer_app`, stille Antwort `total 0`, Beleg per `api/components/show`, Abweichung samt Entscheidung im Issue). Prüfung: `git grep -n 'components/show' -- .agents/skills/refinement-readiness.md` trifft diesen Satz, der auch beide Keys und `total 0` nennt.

## 2. Abgleich

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `tools/openspec/openspec.sh validate sonar-nachbildung-main-abgleich --strict` grün; `git diff --stat origin/main` nennt außer dem Change nur `refinement-readiness.md`.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
