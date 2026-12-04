# Tasks

## 1. Regel

- [x] 1.1 Satz zur Parallelisierung in `.agents/skills/batch-delivery.md` um die Hauptspec als gemeinsamen Dateibereich ergänzen; geprüft durch `grep -n "gemeinsamer Dateibereich" .agents/skills/batch-delivery.md` im Absatz zur Parallelisierung.
- [x] 1.2 `.agents/skills/deliver-issues/SKILL.md`: „disjunkten Dateibereichen“ verweist auf den Batch-Vertrag; geprüft durch `git grep -n -i "Dateibereich" -- .agents` ohne abweichende Beschreibung.

## 2. Prüfung

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
