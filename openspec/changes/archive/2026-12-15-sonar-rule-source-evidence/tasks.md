# Tasks

## 1. Umsetzung

- [x] 1.1 `.agents/skills/refinement-readiness.md`, Punkt zum Fremdwerkzeug-Verhalten: nach dem Apple-Teil den im Refinement von #1037 festgelegten Sonar-Absatz anhängen. Prüfung: `git grep -n` trifft im selben Punkt `SonarSource/sonar-python`, `api/plugins/installed`, `sonar-dotnet`, `sonar-analyzer-commons.version`, `master` mit Commit-SHA und `api/rules/show`.

## 2. Abschluss

- [x] 2.1 `scripts/lint.sh` und `tools/openspec/node_modules/.bin/openspec validate sonar-rule-source-evidence --strict` grün; Anforderungstext höchstens 500 Zeichen (`wc -m`).
