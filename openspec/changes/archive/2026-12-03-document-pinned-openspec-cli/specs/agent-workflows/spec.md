## ADDED Requirements

### Requirement: Pfad der gepinnten OpenSpec-CLI nennen
Der Abschnitt „OpenSpec“ in `.agents/instructions/code-review.instructions.md` SHALL die gepinnte OpenSpec-CLI nennen: einmal pro Worktree `npm ci --ignore-scripts --prefix tools/openspec`, dann `tools/openspec/node_modules/.bin/openspec` statt `openspec`. `implement-issue`, `pr-delivery` und `code-review` SHALL dafür auf diesen Abschnitt verweisen, statt die Regel zu wiederholen.

#### Scenario: Erster OpenSpec-Befehl in einem neuen Worktree
- **GIVEN** ein Agent setzt ein Issue in einem frischen Worktree ohne global installierte OpenSpec-CLI um
- **WHEN** er `implement-issue` Schritt 1 vor dem Proposal liest
- **THEN** installiert er die gepinnte CLI unter `tools/openspec/` und ruft sie über `tools/openspec/node_modules/.bin/openspec` auf, ohne die Workflow-Datei zu durchsuchen

#### Scenario: Delegierter Reviewer prüft Specs
- **GIVEN** ein Reviewer erhält über `code-review` die Review-Instructions für einen PR mit OpenSpec-Change
- **WHEN** er `openspec validate --specs --strict` ausführen will
- **THEN** findet er im Abschnitt „OpenSpec“ den Pfad der gepinnten CLI und lässt die Spec-Prüfung nicht als „nicht verfügbar“ aus
