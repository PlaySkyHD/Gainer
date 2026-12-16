# Tasks

## 1. Regel

- [x] 1.1 `.agents/skills/refinement-readiness.md`, Designphase, Punkt „Legt das Design dieselbe Regel in mehreren Zieldateien fest …“: Satz zur Suche bestehender Nennungen anhängen (je Begriff der Regel und jeder Ausnahme, jeder Treffer im Scope oder begründet unverändert, Suche ohne Treffer an der geänderten Stelle oder mit Exit größer 1 gilt als nicht ausgeführt, Beispiel #1103). Prüfung: `git grep -n -F -- '-- .agents openspec/specs' -- .agents/skills/refinement-readiness.md` und `git grep -n -e 'jeder Ausnahme' -e 'begründet unverändert' -e 'nicht ausgeführt' -- .agents/skills/refinement-readiness.md` treffen den Punkt.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/openspec.sh validate geaenderte-regel-nennungen-suchen --strict`, `python3 scripts/check_skill_layers.py` und `scripts/lint.sh` grün.
