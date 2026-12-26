# Tasks

## 1. Prüfung

- [x] 1.1 `tests/skills/test_check_ios_sources.py`: Tests für gemeldete und nicht gemeldete Rümpfe sowie für `main()` auf einem temporären Baum ergänzen. Prüfung: Sie schlagen ohne die Erweiterung des Skripts fehl.
- [x] 1.2 `scripts/check_ios_sources.py` um die Prüfung leerer Funktionen erweitern; der Docstring nennt beide Prüfungen, den Ausschluss von `*.g.swift` und die Exit-Codes. Prüfung: `python3 -m unittest tests.skills.test_check_ios_sources` ist grün, `python3 scripts/check_ios_sources.py` endet auf dem Bestand mit Exit 0.

## 2. Texte

- [x] 2.1 `.agents/instructions/ios.instructions.md`, Abschnitt „Swift“: Regel und Prüfbefehl ergänzen. Prüfung: `git grep -n 'swift:S1186' -- .agents/instructions/ios.instructions.md` findet eine Zeile.
- [x] 2.2 `.github/workflows/mobile.yml`: Schrittname `Swift files registered, no empty functions`. Prüfung: `git grep -n 'Swift files registered, no empty functions' -- .github/workflows/mobile.yml` findet eine Zeile; der Job `flutter-checks` der PR-CI ist grün.

## 3. Abschluss

- [x] 3.1 `scripts/lint.sh` und `tools/openspec/openspec.sh validate --all --strict` melden keinen Befund aus dieser Änderung.
