## ADDED Requirements

### Requirement: Test der Swift-Prüfung liest die Dateilisten aus dem Skript
`tests/skills/test_check_shared_swift.py` SHALL die Dateinamen für seinen Testbaum aus den Arrays `SOURCES` und `TESTS` in `scripts/check_shared_swift.sh` ableiten und keine eigene Kopie der Listen führen. Fehlt ein Array oder ist es leer, SHALL der Test mit einer Meldung scheitern, die Array und Skript nennt.

#### Scenario: Neue Datei nur im Skript eingetragen
- **GIVEN** eine neue Foundation-only-Datei und ihr Test stehen nur in `SOURCES` und `TESTS` des Skripts
- **WHEN** `python3 -m unittest tests.skills.test_check_shared_swift` läuft
- **THEN** ist der Lauf ohne Änderung an der Testdatei grün

#### Scenario: Array fehlt oder ist leer
- **GIVEN** `SOURCES` oder `TESTS` fehlt im Skript oder enthält keinen Dateinamen
- **WHEN** der Test die Listen liest
- **THEN** scheitert er mit „<Array> missing or empty in <Skriptpfad>“
