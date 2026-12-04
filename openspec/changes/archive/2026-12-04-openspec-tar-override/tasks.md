# Tasks

## 1. Test

- [x] 1.1 `tests/skills/test_openspec_tooling_lock.py`: eingebettete Lock-Beispiele mit tar 8.1.2 (besteht), ohne `node_modules/tar` (bestehen) und 7.5.24 (schlägt fehl); Prüfung des Repository-Locks vorher rot gesehen.

## 2. Override

- [x] 2.1 `overrides.tar = "^8.0.2"` und Begründung in `tools/openspec/package.json`; Lock per `npm install --ignore-scripts --prefix tools/openspec` neu erzeugt; `npm audit --prefix tools/openspec` meldet 0 Lücken; `openspec validate --specs --strict` grün.

## 3. Prüfung

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; CI-Job „OpenSpec archived and valid“ prüft die Installation per `npm ci`.
