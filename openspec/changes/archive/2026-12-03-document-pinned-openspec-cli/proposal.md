## Why

Bei der Lieferung von #546 (PR #549) brach der erste OpenSpec-Schritt mit `openspec: command not found` ab. Die CLI ist nur gepinnt unter `tools/openspec/` (package.json und Lockfile) und nicht global installiert; keine Datei unter `.agents/` nannte `tools/openspec`. Der Agent las die Installation aus `.github/workflows/openspec.yml` heraus, und beide delegierten Reviewer ließen `openspec validate` als „nicht verfügbar“ aus (#550).

## What Changes

- Der Abschnitt „OpenSpec“ in `.agents/instructions/code-review.instructions.md` nennt die gepinnte CLI: einmal pro Worktree `npm ci --ignore-scripts --prefix tools/openspec`, dann `tools/openspec/node_modules/.bin/openspec` statt `openspec`, dieselbe Version wie `.github/workflows/openspec.yml`. Diese Datei ist bereits die zentrale OpenSpec-Regel und gehört zu jedem Reviewer-Brief.
- `implement-issue` Schritt 1 richtet die CLI vor dem ersten OpenSpec-Befehl danach ein; `pr-delivery` Schritt 1 und `code-review` Schritt 4 verweisen auf denselben Abschnitt, statt die Regel zu wiederholen.

Non-Goals: Änderungen an den von OpenSpec generierten `openspec-*`-Skills, an der CLI-Version oder an CI.

## Capabilities

### Modified Capabilities
- agent-workflows: Skills und Review-Regeln nennen den Pfad der gepinnten OpenSpec-CLI.
