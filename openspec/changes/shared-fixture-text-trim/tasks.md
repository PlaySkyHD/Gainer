# Tasks

## 1. Backend-Instruction

- [x] 1.1 In `.agents/instructions/backend.instructions.md` direkt nach der Fixture-Regel für Kennzahlen (Abschnitt „MCP-Connector“) den Punkt zu gleichem Trim von Texteingaben einfügen; Prüfung: `git grep -n -e 'U+FEFF' -e 'CardioTemplateRules.Trim' -- .agents/instructions/backend.instructions.md` trifft in der Zeile direkt nach „Rechnet die App eine Kennzahl selbst“, und die Zeile nennt `String.trim`, `string.Trim()` und beide Fixture-Fälle.
- [x] 1.2 Zitierte Vorbilder prüfen; Prüfung: `git grep -n 'CardioTemplateRules' -- src/Gainer.Core/Training/CardioTemplates.cs` und `git grep -n -e 'Name nur aus Sonderleerzeichen' -e 'Name 100 Zeichen nach Trim von BOM' -- contracts/fixtures/cardio-templates.json` treffen.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate shared-fixture-text-trim --strict`, `scripts/lint.sh` (lokal fehlende Werkzeuge wie ruff, shellcheck, actionlint und zizmor belegt der CI-Job `lint`) sowie `python3 scripts/check_skill_layers.py` und die Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive shared-fixture-text-trim -y`, danach `openspec validate --specs --strict`.
