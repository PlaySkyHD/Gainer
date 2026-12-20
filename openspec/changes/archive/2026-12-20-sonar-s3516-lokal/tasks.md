# Tasks

## 1. Prüfung

- [x] 1.1 Regressionstests in `tests/skills/test_check_sonar_python.py`: Treffer für `missing()` aus `93735dc0` und das Beispiel aus dem Issue; kein Treffer bei verschiedenen Werten, `return` ohne Wert, `return None`, verschachtelter Funktion, `raise` im Rumpf abweichender Literal-Schreibweise gleicher Länge (`0x10`/`0o20`) und Ellipsis. Rot vor der Umsetzung beobachten.
- [x] 1.2 `S3516` und Methode `s3516` in `scripts/check_sonar_python.py`, Docstring erweitern; Tests grün.

## 2. Instruction und Nachweise

- [x] 2.1 `agent-config.instructions.md`: S3516 aus der Liste ohne lokales Werkzeug in die Aufzählung zu `scripts/check_sonar_python.py` verschieben, Hook- und Exitcode-Hinweis behalten.
- [x] 2.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `scripts/lint.sh` grün; `scripts/check_sonar_python.py` meldet auf `git ls-files '*.py'` nichts und auf dem Issue-Beispiel `python:S3516` mit Exit 1.
