## MODIFIED Requirements

### Requirement: Pfad der gepinnten OpenSpec-CLI nennen
Der Abschnitt „OpenSpec“ in `.agents/instructions/code-review.instructions.md` SHALL die gepinnte OpenSpec-CLI nennen: einmal pro Worktree `npm ci --ignore-scripts --prefix tools/openspec`, dann `tools/openspec/openspec.sh` statt `openspec`. Der Wrapper SHALL `OPENSPEC_TELEMETRY=0` setzen. `implement-issue`, `pr-delivery` und `code-review` SHALL dafür auf diesen Abschnitt verweisen, statt die Regel zu wiederholen.

#### Scenario: Erster OpenSpec-Befehl in einem neuen Worktree
- **GIVEN** ein Agent setzt ein Issue in einem frischen Worktree ohne global installierte OpenSpec-CLI um
- **WHEN** er `implement-issue` Schritt 1 vor dem Proposal liest
- **THEN** installiert er die gepinnte CLI unter `tools/openspec/` und ruft sie über `tools/openspec/openspec.sh` auf, ohne die Workflow-Datei zu durchsuchen

#### Scenario: Delegierter Reviewer prüft Specs
- **GIVEN** ein Reviewer erhält über `code-review` die Review-Instructions für einen PR mit OpenSpec-Change
- **WHEN** er `openspec validate --specs --strict` ausführen will
- **THEN** findet er im Abschnitt „OpenSpec“ den Pfad der gepinnten CLI und lässt die Spec-Prüfung nicht als „nicht verfügbar“ aus

#### Scenario: Kein Telemetrie-Hinweis
- **GIVEN** die gepinnte CLI ist installiert, `HOME` ist leer und `CI` ist nicht gesetzt
- **WHEN** ein Agent `tools/openspec/openspec.sh validate --specs --strict` ausführt
- **THEN** schreibt die CLI keinen Telemetrie-Hinweis auf stderr und legt keine Datei unter `HOME` an, also keine `anonymousId`

#### Scenario: CLI fehlt
- **GIVEN** in einem Worktree ist die gepinnte CLI unter `tools/openspec/node_modules/.bin/` nicht installiert
- **WHEN** ein Agent `tools/openspec/openspec.sh` aus einem beliebigen Arbeitsverzeichnis aufruft
- **THEN** endet der Wrapper mit Exit 1 und nennt `npm ci --ignore-scripts --prefix tools/openspec`
