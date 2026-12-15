# Tasks

## 1. Umsetzung

- [x] 1.1 `scripts/check_sonar_python.py`: `Module.s5899()` und `Module.s7494()` nach design.md, Docstring um beide Regeln und ihre Grenzen ergänzen. Prüfung: AK 1 aus #1078 mit `b8ab8fc9:tests/skills/test_githooks.py` (Z. 38) und `5ee694d1:scripts/check_sonar_python.py` (Z. 69) in einem Temp-Verzeichnis unter dem Arbeitsverzeichnis.
- [x] 1.2 `tests/skills/test_check_sonar_python.py`: je Äquivalenzklasse ein Befund- und Nicht-Befund-Fall für S5899 und S7494. Prüfung: Tests rot vor 1.1, grün danach.
- [x] 1.3 `tests/skills/test_testflight_refresh.py:181` als Dict-Comprehension. Prüfung: `python3 -m unittest tests.skills.test_testflight_refresh`.
- [x] 1.4 `.agents/instructions/agent-config.instructions.md`: Klammer zu `check_sonar_python.py` um S5899/S7494, S5899-Eintrag mit „genau einer Basis“ und transitiver Erbkette. Prüfung: `git grep -n` aus AK 4.

## 2. Abschluss

- [x] 2.1 Coverage wie Schritt „Python tests with coverage“, `scripts/lint.sh` grün, mit einem Helfer wie `copy_wrapper(self)` `Failed: sonar-python`; `tools/openspec/openspec.sh validate sonar-s5899-s7494-lokal --strict` grün, Anforderungstext höchstens 500 Zeichen.
