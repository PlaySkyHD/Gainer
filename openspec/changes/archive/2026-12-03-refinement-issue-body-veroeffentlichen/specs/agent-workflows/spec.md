## ADDED Requirements

### Requirement: Skriptgestütztes Veröffentlichen des Issue-Bodys im Refinement
Refinement SHALL den Issue-Body über `.agents/skills/refinement/scripts/publish_issue_body.py` mit `--body-file` und `--base-body-file` speichern. Das Skript SHALL vor dem Schreiben den aktuellen Body nach `rstrip()` mit dem Basis-Body vergleichen, bei Abweichung ohne PATCH mit Exit 2 (`conflict`) abbrechen, sonst schreiben, unabhängig zurücklesen und `updated` oder `mismatch` (Exit 1) melden. `refinement` SHALL das Skript in `direct_scripts` deklarieren.

#### Scenario: Fremdänderung am Body
- **GIVEN** der aktuelle Body weicht nach `rstrip()` vom Basis-Body ab und gleicht nicht dem Entwurf
- **WHEN** der Agent das Skript ausführt
- **THEN** sendet es keinen PATCH, meldet `conflict` mit Unified Diff und endet mit Exit 2

#### Scenario: Nur abschließender Zeilenumbruch verschieden
- **GIVEN** aktueller Body und Basis-Body unterscheiden sich nur im abschließenden Zeilenumbruch, ebenso der zurückgelesene Body und die Datei
- **WHEN** der Agent das Skript ausführt
- **THEN** schreibt es den Entwurf und meldet `updated` mit Exit 0

#### Scenario: Rücklesen weicht ab
- **GIVEN** der nach dem PATCH zurückgelesene Body gleicht nach `rstrip()` nicht der Datei
- **WHEN** das Skript vergleicht
- **THEN** meldet es `mismatch` und endet mit Exit 1

### Requirement: Erlaubte Dateipfade für das Body-Skript
`publish_issue_body.py` SHALL `--body-file` und `--base-body-file` nur lesen, wenn sie nach `realpath` im Arbeitsverzeichnis oder im System-Temp-Verzeichnis liegen, damit ein Agent darüber keine beliebigen Dateien veröffentlicht.

#### Scenario: Entwurfsdatei außerhalb erlaubter Verzeichnisse
- **GIVEN** `--body-file` zeigt nach `realpath` weder ins Arbeitsverzeichnis noch ins Temp-Verzeichnis
- **WHEN** der Agent das Skript ausführt
- **THEN** liest es die Datei nicht, sendet keine Anfrage und endet mit Exit 1
