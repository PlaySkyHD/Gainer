## REMOVED Requirements

### Requirement: Coverage-Gate und Testregeln für Agent-Skripte
**Reason**: Ihr letzter Satz verlangte `python:S1871` ohne Einschränkung, obwohl Ruff `SIM114` benachbarte gleiche Zweige lokal meldet (#1042); ein MODIFIED darf das zugehörige Szenario nicht streichen.
**Migration**: Coverage-Gate und Subprozess-Regel stehen unverändert in „Coverage-Gate und Subprozess-Regel für Agent-Skripte“; S1871 und S5906 samt Szenario in „Sonar-Liste nennt nicht benachbarte gleiche Zweige und spezifische Assertions“.

## ADDED Requirements

### Requirement: Sonar-Liste nennt nicht benachbarte gleiche Zweige und spezifische Assertions
Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` SHALL `python:S1871` für gleiche mehrzeilige Zweige einer `if`/`elif`/`else`-Kette, die nicht direkt aufeinander folgen (benachbarte meldet Ruff `SIM114` lokal), und `python:S5906` je mit Abhilfe nennen.

#### Scenario: Agent schreibt nicht benachbarte gleiche Zweige und eine Vergleichs-Assertion
- **GIVEN** ein Agent schreibt `if`/`elif`/`elif`, deren erster und dritter Zweig denselben mehrzeiligen Rumpf haben, und `assertTrue(a <= b)`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste `python:S1871` mit der Abhilfe, die Bedingungen zusammenzuführen, und `python:S5906` mit der Abhilfe `assertLessEqual(a, b)`

### Requirement: Lokale Prüfung von Sonar python:S5778 und python:S3358
`scripts/check_sonar_python.py` SHALL in Python-Dateien `assertRaises`-, `assertRaisesRegex`- und `pytest.raises`-Blöcke mit mehr als einem möglicherweise werfenden Aufruf (`python:S5778`, Ausnahmen wie SonarPython `SingleInvocationUtils`) und bedingte Ausdrücke innerhalb eines bedingten Ausdrucks außerhalb von Comprehensions (`python:S3358`) mit Pfad, Zeile und Regel melden und dann mit Exit 1 enden. `scripts/lint.sh` SHALL es als Prüfung `sonar-python` ausführen.

#### Scenario: Fixture-Aufruf im assertRaises-Block
- **GIVEN** eine neue Testdatei mit `with self.assertRaisesRegex(ValueError, "x"): run(snapshot("a"))` in einer `TestCase`-Methode
- **WHEN** `scripts/lint.sh` läuft
- **THEN** nennt die Ausgabe Datei, Zeile und `python:S5778`, `Failed:` enthält `sonar-python` und der Exit-Code ist 1

#### Scenario: Vorab gebaute Fixture
- **GIVEN** ein `assertRaisesRegex`-Block, dessen Fixture vor dem `with` gebaut ist und der neben dem geprüften Aufruf nur `str(...)` aufruft
- **WHEN** `scripts/check_sonar_python.py` die Datei prüft
- **THEN** meldet es keinen Befund und endet mit Exit 0

#### Scenario: Verschachtelter bedingter Ausdruck
- **GIVEN** `x + (a if c else "") if d else y` in einer Zuweisung und dieselbe Verschachtelung in einer List-Comprehension
- **WHEN** `scripts/check_sonar_python.py` die Datei prüft
- **THEN** meldet es nur die Zuweisung mit `python:S3358`

### Requirement: Coverage-Gate und Subprozess-Regel für Agent-Skripte
Die Instruction `.agents/instructions/agent-config.instructions.md` SHALL das Sonar-Gate von 80 % Coverage neuer Zeilen und getrennt davon `fail_under = 80` in `.coveragerc-skills` für den Gesamtbericht nennen. Sie SHALL festhalten, dass Subprozess-Läufe nicht gemessen werden, Tests neue Skripte über `main(argv)` aufrufen (Vorbild `run_script`) und lokal mit `COVERAGE_FILE` im Temp-Verzeichnis gemessen wird.

#### Scenario: Agent schreibt einen Test für ein neues Agent-Skript
- **GIVEN** ein Agent schreibt unter `tests/skills/` einen Test für ein neues Skript unter `.agents/skills/*/scripts/`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt sie das Gate für neue Zeilen, den Aufruf über `main(argv)` mit höchstens einem Subprozess-Test für den CLI-Einstieg, das Vorbild `run_script` in `tests/skills/test_review_brief.py` und `COVERAGE_FILE` im Temp-Verzeichnis, ohne Host-Pfad

## MODIFIED Requirements

### Requirement: Python-Sonar-Regeln für Agent-Skripte
Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` SHALL neben S3776 die in Agent-Skripten beobachteten Regeln `pythonsecurity:S8705`, `python:S6353`, `python:S1192`, `python:S8786`/`python:S6019`, `python:S2190` und `python:S3516` je mit konkreter Abhilfe nennen. Verweise auf Vorbilder SHALL auf Code zeigen, der auf `main` existiert. Die Abhilfen SHALL Rekursion mit klarem Abbruch, benötigte Rückgabewerte und verschiedene CLI-Exitcodes nicht verbieten.

#### Scenario: Agent schreibt ein Python-Skript mit Git-Aufruf und Regex
- **GIVEN** ein Agent bearbeitet eine Datei unter `scripts/**` oder `.agents/skills/*/scripts/*.py`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste S8705 (Refs über stdin, Vorbild `resolve_commit`), S6353 (`\d` statt `[0-9]`), S1192 (Literal ab drei Vorkommen als Konstante) und S8786/S6019 (disjunkte Regex-Klassen, Vorbild `_HEADING`/`_BULLET`)

#### Scenario: Agent durchläuft einen Baum rekursiv
- **GIVEN** ein Agent schreibt in einem Agent-Skript eine Funktion, die Kinderknoten über eine rekursive Comprehension ohne expliziten Abbruch sammelt
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste direkt nach S8786/S6019 die Regel S2190 mit der Abhilfe iterative Arbeitsliste und Vorbild `nested_blocks` in `scripts/pr_wait.py`, ohne Rekursion mit erkennbarem Abbruch pauschal zu verbieten

#### Scenario: Agent schreibt einen SessionStart-Hook mit Warnpfad
- **GIVEN** ein Agent schreibt einen Hook, dessen `main` im Warn- und im Normalpfad denselben Wert zurückgibt und dessen Rückgabe niemand auswertet
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste die Regel S3516 mit der Abhilfe `main` ohne Wert-Rückgabe, Aufruf nur über `main()` und Subprozess-Prüfung auf Exit 0, Vorbild `main` in `.agents/hooks/stale_checkout_notice.py`, und hält fest, dass benötigte Rückgabewerte und unterschiedliche CLI-Exitcodes erhalten bleiben
