# Tasks

## 1. Regel schärfen

- [x] 1.1 Satz zum fertigen Code in `.agents/skills/refinement-readiness.md` ersetzen. Prüfung: `git grep -n -o -F 'eine nicht abgefangene Python-Ausnahme endet mit Exit 1' -- .agents` zeigt genau einen Treffer, `git grep -c -F 'Shell-Code zusätzlich gegen die Sonar-Liste' -- .agents/skills/refinement-readiness.md` zeigt `1`.

## 2. Abschluss

- [x] 2.1 `tools/openspec/openspec.sh validate check-prescribed-code-against-issue --strict` und `python3 scripts/check_skill_layers.py` sind grün.
