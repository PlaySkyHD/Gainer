# Tasks

## 1. Regel und Verweise

- [x] 1.1 In `.agents/skills/specialist-routing.md` nach „Graph-Navigation“ den Abschnitt `## Modell für Unteragenten` mit den drei Punkten aus dem Refinement von #900 einfügen (`sonnet` für lesende Recherche in Claude Code, Ausnahme Review/Audit/Umsetzung, Codex unberührt); Prüfung: `grep -n -A6 '^## Modell für Unteragenten' .agents/skills/specialist-routing.md` zeigt die drei Punkte.
- [x] 1.2 In `.agents/skills/refinement/SKILL.md` den Satz „Die Bedingungen und Motion-Auswahl stehen in …“ um das Modell lesender Unteragenten erweitern, bestehenden Link nutzen; in `.agents/skills/batch-delivery.md` zwischen „Standardmäßig seriell liefern; …“ und „Nach jedem abgeschlossenen fachlichen Schritt …“ einen Verweis-Absatz auf `specialist-routing.md#modell-für-unteragenten` einfügen; Prüfung: `git grep -n -i sonnet -- .agents` trifft nur `retro/SKILL.md` und `specialist-routing.md`, `git grep -n -i -E "fest vorgeschriebenes Modell|fest verdrahtete" -- .agents` zeigt nur Regeln für Review, Audit oder Delivery-Delegation.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate subagent-model-choice --strict`, `python3 scripts/check_skill_layers.py` und die Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive subagent-model-choice -y`, danach `openspec validate --specs --strict`.
