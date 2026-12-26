## ADDED Requirements

### Requirement: Mypy prüft auf jedem Host wie in der CI
`pyproject.toml` SHALL in `[tool.mypy]` `platform = "linux"` setzen, damit `scripts/lint.sh` auf jedem Betriebssystem dieselben Plattformzweige prüft wie der Job `lint`.

#### Scenario: Lint unter Windows
- **GIVEN** eine unveränderte Python-Datei, die eine nur unter POSIX vorhandene Funktion wie `os.fchmod` aufruft
- **WHEN** `scripts/lint.sh` unter Windows läuft
- **THEN** meldet Mypy dafür keinen Fehler
