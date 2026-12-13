# Tasks

## 1. Regel und Verweise

- [x] 1.1 Abschnitt „Bestand vor der ersten Produktfrage“ in `.agents/skills/refinement-readiness.md` zwischen „Ziel der Refinement-Übergabe“ und „Designphase im Refinement“ einfügen. Prüfung: `git grep -n "Vor der ersten Produktfrage" -- .agents/skills/refinement-readiness.md` trifft.
- [x] 1.2 Verweise in `.agents/skills/refinement/SKILL.md` Schritt 3 und `.agents/skills/refine-issue/SKILL.md` auf `../refinement-readiness.md#bestand-vor-der-ersten-produktfrage` setzen, ohne die Regel zu wiederholen. Prüfung: `git grep -n "Vor der ersten Produktfrage"` trifft dort nicht, Anker existiert.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` (lokal fehlen ruff/shellcheck u. a.; Diff ohne Python/Shell, belegt CI-Job `lint`) und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.2 `openspec validate refinement-evidence-before-questions --strict` grün; nach Archiv `openspec validate --specs --strict` grün.
