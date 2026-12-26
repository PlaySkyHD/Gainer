## ADDED Requirements

### Requirement: Reine Kommentaränderungen wählen keine Flutter-Tests
`scripts/affected_flutter_tests.py` SHALL eine Datei, die sich gegenüber der Merge-Basis nur in Leerzeilen und in mit `//` beginnenden Zeilen unterscheidet, nicht als geändert zählen und auf stderr nennen. Neue, gelöschte oder nicht lesbare Dateien sowie Dateien, die in einer der beiden Fassungen einen mehrzeiligen String, einen Blockkommentar oder eine Zeile `// @dart` enthalten, SHALL sie weiter als geändert zählen.

#### Scenario: Doc-Kommentar in zentraler Datei
- **GIVEN** ein Diff ändert in einer Datei unter `apps/mobile/lib` nur Zeilen mit `///`
- **WHEN** der Agent das Skript ausführt
- **THEN** wählt es dafür keine Tests und nennt die Datei auf stderr

#### Scenario: Codeänderung neben Kommentar
- **GIVEN** ein Diff ändert in derselben Datei einen Kommentar und eine Codezeile
- **WHEN** der Agent das Skript ausführt
- **THEN** wählt es die Tests, die diese Datei betreffen
