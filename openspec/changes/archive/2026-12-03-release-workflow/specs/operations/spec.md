## ADDED Requirements

### Requirement: Release liefert Backend und App vom selben Commit
Der Workflow `Release` SHALL nur per manuellem Dispatch von `main` laufen. Er SHALL zuerst Version, SHA und Notes prüfen, dann das Backend mit genau dieser SHA in Production deployen, danach für dieselbe SHA die Flutter-Prüfungen und den iOS-Simulator-Lauf ausführen und erst dann die App mit `CFBundleShortVersionString = X.Y.Z` zu TestFlight hochladen. Schlägt eine Prüfung fehl, SHALL kein nachfolgender Job laufen.

#### Scenario: Gültiges Release
- **GIVEN** ein Draft-Release `v0.2.0` mit passenden Notes und eine SHA auf `main`
- **WHEN** `Release` mit `version=v0.2.0` und dieser SHA von `main` gestartet wird
- **THEN** wird zuerst das Backend mit der SHA deployt, danach laufen die Gate-Jobs für dieselbe SHA, und die App wird mit Version `0.2.0` zu TestFlight hochgeladen

#### Scenario: Dispatch von einem anderen Branch
- **GIVEN** `Release` wird von einem Feature-Branch gestartet
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` fehl, und weder Deploy noch Upload noch Veröffentlichung laufen

#### Scenario: Ungültige Version oder SHA
- **GIVEN** die Version ist kein `vMAJOR.MINOR.PATCH`, als Tag bereits vergeben, nicht größer als der höchste `v*`-Tag (ohne Tag: nicht größer als `0.1.0`), oder die SHA ist keine 40-stellige SHA auf `main`
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` mit einer Fehlermeldung fehl, und kein weiterer Job läuft

### Requirement: Release startet nur mit vorbereiteten Notes
`validate` SHALL fehlschlagen, wenn es nicht genau ein Draft-Release mit `tag_name` gleich der Version gibt, dessen Body nach Trim als erste Zeile exakt `<!-- gainer-release-notes: vX.Y.Z sha=<sha> -->` mit derselben Version und SHA trägt und danach mindestens eine Inhaltszeile hat. Die Meldung SHALL auf den Skill `release` verweisen. API-Fehler SHALL als Fehlschlag gelten.

#### Scenario: Notes fehlen oder passen nicht
- **GIVEN** zur Version gibt es keinen Draft, der Body ist leer, der Marker fehlt, nennt eine andere Version oder SHA, oder der Body enthält nur den Marker
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` mit Verweis auf den Skill `release` fehl, und es entstehen weder Deploy, Upload, Tag noch veröffentlichtes Release

#### Scenario: GitHub-API nicht erreichbar
- **GIVEN** die Abfrage der Releases schlägt fehl
- **WHEN** `validate` läuft
- **THEN** schlägt `validate` fehl, statt ein fehlendes Release anzunehmen

### Requirement: Tag und Veröffentlichung erst nach erfolgreicher Auslieferung
Erst wenn Deploy und TestFlight-Upload erfolgreich waren, SHALL `publish` den Tag `vX.Y.Z` auf die SHA anlegen, das Draft-Release veröffentlichen und beides per Rücklesen prüfen. Bei einem Fehler davor SHALL das Release Draft ohne Tag bleiben, und ein erneuter Dispatch mit denselben Werten SHALL möglich sein. Nur `validate` und `publish` SHALL `contents: write` erhalten.

#### Scenario: Upload schlägt fehl
- **GIVEN** das Backend wurde deployt, der TestFlight-Upload schlägt fehl
- **WHEN** der Lauf endet
- **THEN** existiert kein Tag `vX.Y.Z`, das Release ist weiter Draft, und ein erneuter Dispatch mit derselben Version und SHA besteht `validate`

#### Scenario: Erfolgreiches Release
- **GIVEN** Deploy und Upload waren erfolgreich
- **WHEN** `publish` läuft
- **THEN** zeigt Tag `vX.Y.Z` auf die SHA, und das Release ist veröffentlicht

### Requirement: Versionsquelle manueller TestFlight-Uploads
Die manuellen Dispatches von `Deploy production` und `Mobile CI` SHALL mit ihren bisherigen Inputs weiter funktionieren. Ein signierter Build SHALL die Marketing-Version aus dem Input `marketing_version` (Format `X.Y.Z`, sonst Fehler) nehmen, sonst aus dem höchsten `v*`-Tag ohne `v`, sonst aus `pubspec.yaml`. Ein manueller Lauf und ein Release-Lauf SHALL sich nicht gegenseitig abbrechen.

#### Scenario: Manueller Upload nach einem Release
- **GIVEN** der höchste Tag ist `v0.2.0` und `marketing_version` ist leer
- **WHEN** jemand `Mobile CI` mit `upload_testflight` von `main` startet
- **THEN** trägt die App die Version `0.2.0`

#### Scenario: Ungültige Marketing-Version
- **GIVEN** `marketing_version` ist `1.2`
- **WHEN** der signierte Build läuft
- **THEN** schlägt der Schritt vor dem Zugriff auf die Signierung mit einer Fehlermeldung fehl
