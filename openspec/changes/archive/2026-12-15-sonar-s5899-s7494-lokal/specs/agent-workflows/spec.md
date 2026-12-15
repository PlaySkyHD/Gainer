## ADDED Requirements

### Requirement: Lokale Prüfung von Sonar python:S5899 und python:S7494
`scripts/check_sonar_python.py` SHALL auch `python:S5899` melden: eine Methode einer Klasse mit genau einer Basis, die in der Datei auf `unittest`-`TestCase` zurückgeht, ohne Dekorator und ohne Parameter außer `self`, deren Name nicht mit `test` oder `_` beginnt, keine TestCase-Methode ist und in keiner Methode der Klasse vorkommt. Dazu `python:S7494`: `dict(...)` mit einem Generator als einzigem Argument, dessen Element weder Tupel-Literal noch Tupel liefernder Aufruf ist.

#### Scenario: Helfer der Basisklasse, den nur die Unterklasse aufruft
- **GIVEN** eine Klasse `Base(unittest.TestCase)` mit `def copy_wrapper(self)` und eine Unterklasse `T(Base)`, deren Test `self.copy_wrapper()` aufruft
- **WHEN** `scripts/check_sonar_python.py` die Datei prüft
- **THEN** nennt die Ausgabe die Zeile der `def`, `Base.copy_wrapper` und `python:S5899`, und der Exit-Code ist 1

#### Scenario: Ausgenommene Methoden
- **GIVEN** eine `unittest.TestCase`-Klasse mit `setUp(self)`, `_helper(self)` und `helper(self, value)`, die keine Methode der Klasse aufruft
- **WHEN** `scripts/check_sonar_python.py` die Datei prüft
- **THEN** meldet es kein `python:S5899`

#### Scenario: dict mit verschachteltem Generator
- **GIVEN** die Zeile `dict(b for x in xs for b in g(x))`
- **WHEN** `scripts/check_sonar_python.py` die Datei prüft
- **THEN** nennt die Ausgabe die Zeile und `python:S7494`, und der Exit-Code ist 1

#### Scenario: dict mit unverändertem Tupel
- **GIVEN** die Zeile `dict((k, v) for k, v in xs)`
- **WHEN** `scripts/check_sonar_python.py` die Datei prüft
- **THEN** meldet es kein `python:S7494`
