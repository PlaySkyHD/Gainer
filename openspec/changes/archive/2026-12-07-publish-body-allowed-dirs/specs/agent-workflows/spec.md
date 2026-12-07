## ADDED Requirements

### Requirement: Abgelehnter Pfad nennt die erlaubten Verzeichnisse
Lehnt das Veröffentlichungsskript des Refinements eine Entwurfs- oder Basisdatei außerhalb von Arbeits- und Temp-Verzeichnis ab, SHALL es mit Exit 1 ohne GitHub-Zugriff enden und in der Meldung beide erlaubten Verzeichnisse nennen. Die Refinement-Anleitung SHALL zum Anlegen der Dateien `mktemp -d` ohne Pfad empfehlen und festhalten, dass dies `TMPDIR` folgt und ein fester Pfad wie `/tmp/…` außerhalb liegen kann.

#### Scenario: Entwurf unter festem /tmp bei abweichendem TMPDIR
- **GIVEN** Arbeitsverzeichnis und Temp-Verzeichnis sind zwei verschiedene Ordner und die Entwurfsdatei liegt in keinem davon
- **WHEN** der Agent das Veröffentlichungsskript mit dieser Datei aufruft
- **THEN** endet es mit Exit 1, die Meldung nennt das Arbeits- und das Temp-Verzeichnis, und es erfolgt kein Lese- oder Schreibzugriff auf GitHub

#### Scenario: Anleitung zum Ablageort
- **GIVEN** ein Agent bereitet in Schritt 7 des Refinements Entwurf und Basis-Body vor
- **WHEN** er die Anleitung liest
- **THEN** nennt sie `mktemp -d` ohne Pfad und `TMPDIR` als maßgebliches Temp-Verzeichnis
