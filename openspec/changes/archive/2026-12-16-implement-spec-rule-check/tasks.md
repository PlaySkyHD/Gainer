# Tasks

## 1. Regel in implement-issue

- [x] 1.1 `.agents/skills/implement-issue/SKILL.md`, Schritt 2: Satz zum Abgleich mit Verweis auf `refinement-readiness.md` nach „… wie in der Designphase von [refinement-readiness.md](../refinement-readiness.md) behandeln.“ ergänzen; Prüfung `git grep -n 'beide Fassungen nebeneinanderlegen' -- .agents/skills/implement-issue/SKILL.md` trifft Schritt 2

## 2. Prüfungen

- [x] 2.1 Fassungen nebeneinanderlegen: Skill-Satz und ADDED-Anforderung nennen dieselben Bedingungen (Auslöser Regel auch unter `.agents/`, vor dem Archivieren, beide Fassungen, fehlende Bedingungen oder Ausnahmen in den Delta, Verweis auf `refinement-readiness.md`)
- [x] 2.2 Anforderungstext ohne Szenarien höchstens 500 Zeichen (`wc -m`), `tools/openspec/openspec.sh validate implement-spec-rule-check --strict` grün
- [x] 2.3 `scripts/lint.sh` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün

## Workflow follow-up

- Archivieren mit `openspec archive implement-spec-rule-check -y`, danach `openspec validate --specs --strict`.
