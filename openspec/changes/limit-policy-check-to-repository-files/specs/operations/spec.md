## ADDED Requirements

### Requirement: Repository-Richtlinie prüft nur Repository-Dateien
`scripts/Test-ReleaseSafety.ps1 -CheckRepositoryPolicy` SHALL verbotene Abhängigkeiten und nicht freigegebene Medien nur in Dateien suchen, die im Arbeitsverzeichnis vorhanden und von Git getrackt oder neu und nicht ignoriert sind. Kann Git diese Dateien nicht auflisten, SHALL die Prüfung mit Fehler enden. Die Prüfung der mit `-ArtifactPaths` genannten Pfade SHALL auch ignorierte Dateien erfassen.

#### Scenario: Ignorierte Datei beeinflusst die Prüfung nicht
- **GIVEN** ein von Git ignoriertes Verzeichnis mit einer JSON-Datei, die eine verbotene Abhängigkeit nennt, und einer Mediendatei
- **WHEN** die Prüfung mit `-CheckRepositoryPolicy` läuft und die Repository-Dateien keinen Verstoß enthalten
- **THEN** endet sie erfolgreich

#### Scenario: Neue ungetrackte Datei mit Verstoß
- **GIVEN** eine neue, nicht ignorierte Datei mit einer verbotenen Abhängigkeit oder eine neue, nicht ignorierte Mediendatei
- **WHEN** die Prüfung mit `-CheckRepositoryPolicy` läuft
- **THEN** endet sie mit Fehler und nennt die Datei

#### Scenario: Git kann die Dateien nicht auflisten
- **GIVEN** ein Verzeichnis ohne Git-Repository
- **WHEN** die Prüfung mit `-CheckRepositoryPolicy` läuft
- **THEN** endet sie mit Fehler statt mit „passed“

#### Scenario: Release-Artefakt in ignoriertem Verzeichnis
- **GIVEN** ein ignoriertes Verzeichnis `artifacts/` mit einer Datei, die ein mögliches Secret enthält
- **WHEN** die Prüfung mit `-ArtifactPaths artifacts` läuft
- **THEN** endet sie mit Fehler und nennt die Datei
