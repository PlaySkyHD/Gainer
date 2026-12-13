# Tasks

## 1. Skript

- [x] 1.1 `scripts/affected_flutter_tests.py` mit Dateiauswahl, Importgraph, Verdichtung, Befehl und Exit-Codes laut Design; Prüfung: Tests aus 2.1 grün
- [x] 1.2 Akzeptanz am Fall #911: `python3 scripts/affected_flutter_tests.py --base d84bf04b` auf einem Checkout von `07a6c931` nennt `test/ui/nutrition`

## 2. Tests und Coverage

- [x] 2.1 `tests/skills/test_affected_flutter_tests.py` mit temporärem Git-Repo: direkter Import, Nutzer eine Ebene höher, `lib/ui/core`, ungetrackte Datei, Datei unter `test/ui/training`, keine Dart-Änderung, gelöschte Datei, unbekannte Basis → Exit 2, `flutter_test_config.dart` und seine Abhängigkeiten, Plattform-Flag `--exclude-tags golden`; Prüfung: `python3 -m unittest tests/skills/test_affected_flutter_tests.py` grün
- [x] 2.2 `scripts/affected_flutter_tests.py` in `.coveragerc-skills` aufnehmen; Prüfung: `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` grün, `coverage report` über `fail_under`

## 3. Instructions

- [x] 3.1 `.agents/instructions/mobile.instructions.md`: Auswahl der betroffenen Ordner verweist auf das Skript („nur diesen Befehl ausführen, nicht von Hand auswählen“), die Zeilen zu `test/ui/training` und `lib/ui/core` nennen das Skript statt einer Auswahl von Hand; Prüfung: `git grep -n 'grep -rl <Baustein>' -- .agents/instructions/mobile.instructions.md` ohne Treffer

## 4. Prüfungen

- [x] 4.1 `scripts/lint.sh` mit gepinnten Werkzeugen grün (Ruff, Mypy, Complexipy)
- [x] 4.2 `openspec validate affected-flutter-tests-script --strict` grün
