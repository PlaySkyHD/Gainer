# Tasks

## 1. Hinweis ergänzen

- [x] 1.1 `.agents/skills/refinement-readiness.md`, Punkt „Bei UI-Entscheidungen …“, direkt nach „neue Elemente sind im Entwurf als neu erkennbar.“: Hinweis auf die lesbare Golden-Vorschau. Prüfung: `git grep -c 'Lesbare Vorschau' -- .agents/skills/refinement-readiness.md` nennt genau 1; der relative Link zeigt auf eine vorhandene Datei; ``git grep -n 'Lesbare Vorschau: `tool/preview_goldens.sh' -- .agents/instructions/mobile.instructions.md`` hat genau einen Treffer.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `openspec validate readable-golden-preview-hint --strict` grün.
