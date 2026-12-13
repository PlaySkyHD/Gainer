# Tasks

## 1. Tests zuerst

- [x] 1.1 In `tests/skills/test_pr_wait.py` (`EvaluateTests`) Tests ergänzen: nur Backend mit Gate OK und fertigen Checks (`ready`, Info `Sonar playskyhd_gainer_app: not expected, no Sonar job or check on <sha7>`, keine Zeile `Sonar: not expected`), derselbe Snapshot mit laufendem Check (keine `not expected`-Zeile), Spiegelfall nur App (Zeile für `playskyhd_gainer_backend`); Nachweis: neue Tests vor dem Fix rot.

## 2. Umsetzung

- [x] 2.1 `sonar_lines` in `scripts/pr_wait.py` um den gemischten Fall samt Docstring erweitern; Nachweis: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` grün, bestehende Tests unverändert.
- [x] 2.2 `.agents/skills/read-sonar-issues/SKILL.md` nennt die Zeile je Projekt als Beleg; Nachweis: `python3 scripts/check_skill_layers.py` grün.
- [x] 2.3 `scripts/lint.sh`, alle Skill-Tests und `openspec validate pr-wait-sonar-per-project --strict` grün.

## Workflow follow-up

- Archivieren mit Sync nach `openspec/specs/agent-workflows/spec.md`, danach `openspec validate --specs --strict`.
