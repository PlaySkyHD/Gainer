# Tasks

- [x] 1.1 Tests in `tests/skills/test_affected_flutter_tests.py`: Hinweis bei 101 und nicht bei 100 Dateien, `--shards 2` mit jeder Datei genau einmal und eigenem Bericht je Teil, `--shards 0` mit Exit 2, mehr Teile als Dateien, unveränderte Ausgabe ohne `--shards`, keine betroffenen Tests ohne Verzeichnis. Vor der Umsetzung rot.
- [x] 1.2 `scripts/affected_flutter_tests.py`: Dateien zählen, Hinweis, `--shards`, Docstring. Prüfung: Tests aus 1.1 und `scripts/lint.sh` grün, ein ausgegebener Teilbefehl läuft echt und sein Bericht endet mit `done`.
- [x] 1.3 `.agents/instructions/mobile.instructions.md`, „Prüfen“: Aufteilung, Wiederaufnahme und heutige Dateizahl. Prüfung: `git grep -n -e '--shards'` findet die Regel, `python3 scripts/check_skill_layers.py` grün.
- [x] 1.4 Leere Testdateien ergeben keinen leeren Teil, ungeeignete Dateinamen enden mit Exit 2. Prüfung: zwei neue Tests, vor dem Fix rot.
