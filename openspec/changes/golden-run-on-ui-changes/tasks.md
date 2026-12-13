# Tasks

## 1. Regelstellen

- [x] 1.1 `.agents/instructions/mobile.instructions.md`, Golden-Regel im Abschnitt „Prüfen“: knapper Zusatz ohne neue Regelzeile – bei Änderungen unter `apps/mobile/lib/ui/` vor dem PR alle bestehenden Goldens prüfen (x86-64-Linux: `flutter test --tags golden` aus `apps/mobile`; sonst Branch pushen, `goldens.yml` vor dem Erstellen des PR, jede PNG im Artefakt prüfen, unerwartete als Regression beheben und nicht committen; kein Artefakt = unverändert; Beleg PR #808, PR #906). Prüfung: `git grep -n 'lib/ui/' -- .agents/instructions/mobile.instructions.md` zeigt den Zusatz in der Golden-Regel.
- [x] 1.2 `apps/mobile/README.md`, Abschnitt „Golden tests“: dieselbe Aussage auf Englisch. Prüfung: `git grep -n 'lib/ui/' -- apps/mobile/README.md`.
- [x] 1.3 `apps/mobile/dart_test.yaml`, Beschreibung des Tags `golden`: kurzer gleichlautender Zusatz. Prüfung: YAML lädt (`python3 -c 'import yaml;yaml.safe_load(open("apps/mobile/dart_test.yaml"))'`), `git grep -n 'lib/ui/' -- apps/mobile/dart_test.yaml`.

## 2. Abgleich

- [x] 2.1 `openspec validate golden-run-on-ui-changes --strict` grün; `git grep -n -e 'goldens.yml' -e 'tags golden' -- . ':!openspec/changes/archive'` zeigt keine widersprechende Beschreibung, und kein Text enthält einen `grep`-Suchbefehl nach betroffenen Golden-Tests. `scripts/lint.sh` und ein `goldens.yml`-Lauf entfallen (kein Python, keine Shell, kein Workflow, keine Änderung unter `lib/ui`).

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
