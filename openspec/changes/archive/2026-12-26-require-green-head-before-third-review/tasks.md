# Tasks

## 1. Skills

- [x] 1.1 `.agents/skills/implement-issue/SKILL.md`, Absatz „Review-Runden“: Punkt „Vor der dritten Runde“ zwischen „Rundenzählung“ und „Höchstens drei Runden je Issue“ einfügen. Prüfung: `git grep -c '^- \*\*Vor der dritten Runde:\*\*' -- .agents/skills/implement-issue/SKILL.md` liefert `1`, und der Punkt steht vor „Höchstens drei Runden je Issue“.
- [x] 1.2 `.agents/skills/pr-delivery/SKILL.md` Schritt 3: Verweis nach „… vor jeder neuen Runde die bisherige Rundenzahl dort abgleichen.“ einfügen. Prüfung: `git grep -c 'Ausnahme von „direkt“: Vor der dritten Runde' -- .agents/skills/pr-delivery/SKILL.md` liefert `1`.

## 2. Prüfungen

- [x] 2.1 Skill-Text und Spec-Anforderung nebeneinandergelegt: gleiche Bedingungen und Ausnahmen.
- [x] 2.2 `tools/openspec/openspec.sh validate require-green-head-before-third-review --strict` und `python3 scripts/check_skill_layers.py` sind grün.
