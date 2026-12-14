## ADDED Requirements

### Requirement: Git-Hooks validieren geänderte Hauptspecs

`pre-commit` und `pre-push` SHALL bei mindestens einer geänderten Datei unter `openspec/specs/` zusätzlich zur Formatprüfung `openspec validate --specs --strict` mit der gepinnten CLI aus `tools/openspec/` ausführen und bei Fehlschlag oder fehlender CLI mit Exit 1 abbrechen. Ohne solche Datei SHALL der Hook die CLI nicht aufrufen. Scheitern Format- und OpenSpec-Prüfung, SHALL der Hook beide melden.

#### Scenario: Zu lange Anforderung
- **GIVEN** eine gestagte Hauptspec mit einer Anforderung über 500 Zeichen
- **WHEN** `git commit` den `pre-commit`-Hook ausführt
- **THEN** endet der Hook mit Exit 1, zeigt die Meldung der Validierung, und es entsteht kein Commit

#### Scenario: Nur Code oder aktiver Change
- **GIVEN** geänderte Dateien nur außerhalb von `openspec/specs/`, etwa `openspec/changes/<name>/tasks.md`
- **WHEN** der Hook läuft
- **THEN** ruft er die OpenSpec-CLI nicht auf

#### Scenario: CLI fehlt
- **GIVEN** eine geänderte Datei unter `openspec/specs/` und keine CLI unter `tools/openspec/node_modules/.bin/`
- **WHEN** der Hook läuft
- **THEN** endet er mit Exit 1 und nennt `npm ci --ignore-scripts --prefix tools/openspec`
