## ADDED Requirements

### Requirement: Weitere Sonar-Befunde und Duplikationsgrenze für Agent-Skripte
Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` SHALL `python:S5754`, `python:S6395` und `python:S5899` je mit Abhilfe und einem Vorbild nennen, das auf `main` existiert. Der Punkt „Sonar-Gate“ derselben Instruction SHALL höchstens 3 % Duplikation im neuen Code auch für `scripts/**`, `.agents/**` und `tests/skills/**` nennen, mit der Abhilfe, Helfer eines Vorbild-Skripts zu importieren statt zu kopieren.

#### Scenario: CLI-Skript fängt SystemExit
- **GIVEN** ein Agent schreibt in einem Agent-Skript `except SystemExit: return 1`, um Argparse-Fehler zu behandeln
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste `python:S5754` mit `raise` oder `sys.exit(…)` im Zweig und der Abhilfe einer `ArgumentParser`-Unterklasse, deren `error()` `ValueError` wirft (Vorbild `Parser` in `reply_review_comment.py`)

#### Scenario: Regex mit nicht-einfangender Gruppe ohne Quantor
- **GIVEN** ein Agent schreibt in einem Agent-Skript die Regex `(?:[A-Za-z\d-]{0,38})`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste `python:S6395` mit der Abhilfe, die Gruppe wegzulassen, der Ausnahme einer Alternative mit `|` und dem Vorbild `REPO` in `reply_review_comment.py`

#### Scenario: Parameterloser Helfer in einer TestCase-Basisklasse
- **GIVEN** ein Agent schreibt in einer direkten Unterklasse von `unittest.TestCase` eine Methode ohne Dekorator und ohne Parameter außer `self`, die von keiner Methode der Klasse aufgerufen wird
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste `python:S5899` mit dem Präfix `test` oder `_` oder einer Modulfunktion (Vorbild `logged_calls` in `tests/skills/test_githooks.py`)

#### Scenario: Neues Skript übernimmt Helfer eines Vorbilds
- **GIVEN** ein Agent schreibt ein neues Skript unter `scripts/**` und braucht Helfer eines bestehenden Skripts
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihr Punkt „Sonar-Gate“ die Grenze von höchstens 3 % Duplikation im neuen Code und die Abhilfe Import per `sys.path.insert` (Vorbild `scripts/release_guard.py`) statt Kopie
