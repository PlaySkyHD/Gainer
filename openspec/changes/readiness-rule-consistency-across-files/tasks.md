# Tasks

## 1. Regel in der Designphase

- [x] 1.1 In `.agents/skills/refinement-readiness.md`, Designphase, nach „Geordnete Umsetzungsschritte …“ den Punkt zur gleichen Regel in mehreren Zieldateien ergänzen (Wortlaut aus dem Refinement von #1048). Prüfung: `git grep -n "mehreren Zieldateien" -- .agents/skills/refinement-readiness.md` trifft den Punkt vor „## Paketprüfung“.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py` grün.
- [x] 2.2 `openspec validate readiness-rule-consistency-across-files --strict` und `openspec validate --specs --strict` mit der gepinnten CLI unter `tools/openspec` grün.
- [x] 2.3 `scripts/lint.sh` grün.
