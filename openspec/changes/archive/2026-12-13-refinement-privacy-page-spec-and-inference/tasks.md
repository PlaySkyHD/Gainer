# Tasks

## 1. Regel

- [x] 1.1 Datenschutz-Punkt in `.agents/skills/refinement-readiness.md` um den Fundort der Requirements „Datenschutzseite nennt …“ (`openspec/specs/ios-app/spec.md`) und den `git grep`-Befehl ergänzen (#933); Prüfung: `git grep -n "ios-app/spec.md" -- .agents/skills/refinement-readiness.md` trifft den Punkt
- [x] 1.2 Direkt danach Punkt zur Rückschlussrechnung bei ausgeblendeten Werten mit beiden Ausgängen und Beispiel #843/#930 einfügen (#928); Prüfung: `git grep -n "Rückschluss" -- .agents/skills/refinement-readiness.md` trifft den Punkt
- [x] 1.3 Kein Text in `.agents` verlangt `grep -q`-Zeilen für die Datenschutzseite; Prüfung: `git grep -n "privacy.html" -- .agents` leer

## 2. Prüfungen

- [x] 2.1 `openspec validate refinement-privacy-page-spec-and-inference --strict` und `openspec validate --specs --strict` grün
- [x] 2.2 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) grün
