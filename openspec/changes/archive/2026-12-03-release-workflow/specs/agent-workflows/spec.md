## ADDED Requirements

### Requirement: Release-Notes aus archivierten Changes
Das Sammelskript des Skills `release` SHALL für den Bereich vom höchsten semver-Tag `v*` bis `target` JSON mit letztem Tag, Ziel-SHA, `nextVersions`, den dort archivierten Changes (Name, Capabilities, „Why“, „What Changes“), gemergten PRs ohne archivierten Change und `empty` liefern. Ohne Tag SHALL es die gesamte Historie und die Basis `0.1.0` verwenden. Fehler SHALL zu Exit ungleich 0 führen, nie zu einer leeren Liste.

#### Scenario: Bereich mit archivierten Changes
- **GIVEN** seit `v0.2.0` wurde ein Change mit Spec-Ordner `training-session` archiviert
- **WHEN** das Skript läuft
- **THEN** enthält `changes` diesen Change mit Capability `training-session`, „Why“ und „What Changes“, und `nextVersions.minor` ist `0.3.0`

#### Scenario: Keine Änderungen
- **GIVEN** `target` zeigt auf den Commit des letzten Tags
- **WHEN** das Skript läuft
- **THEN** ist `empty` wahr

#### Scenario: Erstes Release
- **GIVEN** es gibt keinen `v*`-Tag
- **WHEN** das Skript läuft
- **THEN** ist `lastTag` null und `nextVersions` ist `0.1.1`, `0.2.0`, `1.0.0`

### Requirement: Release nur nach Zustimmung des Nutzers
Der Skill `release` SHALL Version, Ziel-Commit und deutschsprachige Notes mit dem Marker `<!-- gainer-release-notes: vX.Y.Z sha=<sha> -->` in der ersten Zeile zeigen und erst nach ausdrücklicher Zustimmung des Nutzers den Draft anlegen oder aktualisieren und den Workflow `Release` starten, auch im agentic-Modus. Ohne Änderungen SHALL er ohne Release abbrechen. Er SHALL am Ende Draft- und Run-URL melden.

#### Scenario: Keine Zustimmung
- **GIVEN** der Skill hat Version und Notes gezeigt
- **WHEN** der Nutzer nicht zustimmt
- **THEN** entstehen weder Draft noch Workflow-Lauf

#### Scenario: Nichts zu veröffentlichen
- **GIVEN** das Sammelskript meldet `empty`
- **WHEN** der Skill läuft
- **THEN** bricht er ohne Draft und ohne Dispatch ab und nennt den Grund
