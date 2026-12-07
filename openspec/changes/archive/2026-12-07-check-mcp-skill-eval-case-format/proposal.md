# Proposal

## Why

In PR #726 (Issue #723) fehlte im neuen Eval-Fall `supplement-evidence/caffeine-pre-workout-and-sleep` die Schlusszeile `Input files: tool-results.json` in `prompt.md`. Erst die dritte Review-Runde fand das; die Korrektur kostete eine weitere Review-Runde und einen vollständigen CI-Lauf. Die Konvention für Fälle mit Fixture steht nirgends, und nichts prüft sie automatisch (Issue #727).

## What Changes

- `tests/mcp-skill-evals/README.md`, Absatz „Aufbau je Fall“, beschreibt die Konvention: Ein Fall mit `files/` endet in `prompt.md` mit `Input files: <Dateien>`, setzt in `case.yaml` unter `context:` `scaffold_script: place-files.sh` und hat ein ausführbares `place-files.sh`. Fälle ohne `files/` haben beides nicht. Der Absatz nennt den neuen Test.
- Neuer Test `tests/skills/test_mcp_skill_evals.py` (`unittest`, nur Standardbibliothek, ohne YAML-Parser) prüft diese Konvention für alle Fälle unter `tests/mcp-skill-evals/*/evals/*/` und scheitert mit dem Fallpfad. Er läuft im bestehenden Workflow `skills.yml` ohne Änderung am Workflow.

Non-Goals: Keine Änderung an den bestehenden, bereits konformen Fällen; kein Lauf von `claude plugin eval` (kostenpflichtig); keine Prüfung von `graders/`, `expected_outcome` oder des Inhalts von `place-files.sh`. Keine Breaking Changes, keine Security-Auswirkungen, keine APIs, Datenmodelle oder Backend-Komponenten betroffen; die ausgelieferten MCP-Skills unter `src/Gainer.Api/Mcp/Skills/` bleiben unverändert. Zuordnung: Agent-Entwicklungsumgebung, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Format der MCP-Skill-Eval-Fälle wird geprüft“ (ADDED).

## Impact

- `tests/mcp-skill-evals/README.md`
- `tests/skills/test_mcp_skill_evals.py` (neu), ausgeführt von `.github/workflows/skills.yml` über `unittest discover -s tests/skills`
