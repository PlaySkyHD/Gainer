# Tasks

## 1. Regel

- [x] 1.1 `pr-delivery/SKILL.md` Schritt 9 um die Pflicht ergänzen, den Lesebefehl eines offenen, ganz oder teilweise lesend ausführbaren Nachweises wörtlich mit `<run-id>` in den Abschnitt „Nachweis nach Merge“ des Issue-Bodys aufzunehmen.

## 2. Nachweise

- [x] 2.1 `git grep -n 'Issue-Body' -- .agents/skills/pr-delivery/SKILL.md` trifft Schritt 9; `git grep -n 'Platzhalter für die Run-ID' -- .agents/skills/pr-delivery/SKILL.md .agents/skills/release/SKILL.md` trifft beide Dateien; `git diff origin/main -- .agents/skills/release` ist leer.
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `openspec validate pr-delivery-lesender-nachweis-im-body --strict` grün.
