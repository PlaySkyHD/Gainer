## ADDED Requirements

### Requirement: Format der MCP-Skill-Eval-Fälle wird geprüft
Ein MCP-Skill-Eval-Fall mit Ordner `files/` SHALL in `prompt.md` mit `Input files: <Dateien>` enden, wobei die Liste genau den Dateien unter `files/` entspricht, in `case.yaml` `scaffold_script: place-files.sh` setzen und ein ausführbares `place-files.sh` haben. Ein Fall ohne `files/` SHALL weder eine `Input files:`-Zeile noch `scaffold_script` enthalten. Ein Test im Workflow `skills.yml` SHALL das für alle Fälle prüfen und bei Verstoß den Fallpfad melden.

#### Scenario: Fall mit Fixture ohne Input-files-Zeile
- **GIVEN** ein Fall unter `tests/mcp-skill-evals/<skill>/evals/<fall>/` hat `files/tool-results.json`
- **WHEN** die letzte nichtleere Zeile von `prompt.md` nicht mit `Input files:` beginnt
- **THEN** scheitert der Test in `skills.yml` mit einer Meldung, die den Fallpfad nennt.

#### Scenario: Fall ohne Fixture
- **GIVEN** ein Fall hat keinen Ordner `files/`
- **WHEN** `prompt.md` eine Zeile mit `Input files:` oder `case.yaml` ein `scaffold_script` enthält
- **THEN** scheitert der Test mit dem Fallpfad; ohne beides ist der Fall gültig.
